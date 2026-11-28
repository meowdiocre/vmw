# VBS, HVCI and CPUID passthrough profiles

Two guest profiles, selectable without touching the BCD by hand.

| Profile | VBS | HVCI | Hyper-V role | Guest runs on |
|---|---|---|---|---|
| `full` | on | on | installed | its own L1 hypervisor |
| `baremetal` | off | off | removed | KVM directly, CPUID passes through |

```bash
sudo scripts/hvci_profile.sh full       # VBS + HVCI + Hyper-V
sudo scripts/hvci_profile.sh baremetal  # everything off
```

The script stops the domain, edits the `SYSTEM` hive offline, and restarts
it. `baremetal` also needs the hypervisor stopped at the BCD, which is a
guest command and must be followed by a **graceful** restart:

```powershell
bcdedit /set {current} hypervisorlaunchtype Off
bcdedit /set {current} vsmlaunchtype Off
shutdown /r /t 3 /f
```

A hard `virsh destroy` seconds after `bcdedit` loses the write: the BCD lives
on the vfat ESP and is not flushed. The value silently returns to `Auto` on
the next boot. The same applies to `sc config`, which is why service start
values are written into the hive instead.

## Measured

Guest: Win11 26200, 16 vCPU, host 5800H (Zen3), Vanguard 1.19.3-24.
VMAware runs in the interactive session, never over WinRM.

| Profile | KVM | VMAware | `vgk` |
|---|---|---|---|
| `full` | stock | 1/83, bare metal | `0xC0000365` |
| `baremetal`, intercept kept | patched, `svm_native_cpuid=N` | 2/83, unknown VM | `0xC0000365` |
| `baremetal`, native CPUID | patched, `svm_native_cpuid=Y` | **0/83, 0% likeliness** | `0xC0000365` |
| `full` | patched, leaf 0 + native #DB | **0/83, 0% likeliness** | `0xC0000365` |

With `full` the guest reports `VBSStatus=2`, `ServicesRunning=2` (HVCI) and
`HypervisorPresent=True` while VMAware scores 0/83, so the score is not
bought by turning the features off.

**No profile changes the driver's verdict.** The load fails identically from
a state VMAware scores as 0/83 bare metal.

The load window is ~5 s of `START_PENDING`. A query inside that window
reports task result `267009` (`SCHED_S_TASK_RUNNING`); that is the load in
progress, not a success.

## Native CPUID passthrough

`patches/Kernel/kvm-native-cpuid-passthrough.mypatch`. With
`svm_native_cpuid=1` the guest executes CPUID on the physical CPU, and the
surface matches the host bit for bit:

| Leaf | Host | Guest |
|---|---|---|
| `1:ECX` | `7ed8320b` | `7ed8320b` |
| `6` | `00000004 0 00000001 0` | same |
| `7.0` | `219c97a9 0040069c 00000010` | same except the OS-set `OSPKE` bit |
| `80000001` | `75c237ff` | `75c237ff` |
| `80000007:EDX` | `6799` | `6799` |
| `80000008` | `191ef657` | `191ef657` |
| `8000000A` | `1 8000 0 101bbcff` | same |
| `1:ECX[31]` hypervisor | 0 | **0** |

The switch is a writable module parameter applied on every VMRUN, so it
changes live without a reboot or a module reload:

```bash
echo N > /sys/module/kvm_amd/parameters/svm_native_cpuid   # intercept
echo Y > /sys/module/kvm_amd/parameters/svm_native_cpuid   # passthrough
```

### What the passthrough costs, and why RDPRU mattered

With the intercept cleared, VMAware's `interrupt shadows` and `single step
behavior` both fired. Both checks execute a stub with the trap flag set and
require a `#DB` immediately after `CPUID`, then repeat with `RDPRU`. The
stub's fallback is the `#UD` from the bytes after it.

The cause was `RDPRU`: `svm.c` sets `INTERCEPT_RDPRU` and
`SVM_EXIT_RDPRU` routes to `kvm_handle_invalid_op`. As long as the guest's
`0x80000008:EBX` was masked, bit 4 read 0 and the RDPRU half of each check
was skipped. True passthrough advertises RDPRU, so the checks ran and hit
the injected `#UD`. Clearing the intercept — at the site that actually sets
it, after `INTERCEPT_XSETBV`, not before it — takes VMAware to **0/83**.

Two ordering traps when editing this block: `INTERCEPT_RDPRU` is set *after*
`INTERCEPT_XSETBV`, and `DB_VECTOR` is set after `UD_VECTOR`, so a clear
placed with the other `clr_` calls is silently overwritten.

`#DB` delivery and the debug-register intercepts were tested separately and
made no difference; neither did `clr_dr_intercepts`. Keeping the DR
intercepts is the safer default, because KVM cannot emulate single-step
without them.

### Native MSR handling

The same patch makes unknown MSR access fall through to the hardware
(`rdmsrq_safe`/`wrmsrq_safe`), accepts every `MSR_K8_HWCR` bit, relaxes
`MTRRphysMask` validation and drops the XCR0/XSS capability checks.

`MSR_K8_HWCR` is not optional: Windows 11 writes bit 30 at boot and
upstream KVM rejects anything outside `BIT(18)|BIT(24)`, so the resulting
`#GP` leaves the guest hung with `Unhandled WRMSR(0xc0010015)` in dmesg and
no network.

### MCE bank count

`MCG_CAP` (MSR `0x179`) is not passed through by default. KVM sets
`vcpu->arch.mcg_cap = KVM_MAX_MCE_BANKS` and then QEMU overwrites it with its
own default of 10 banks, so the guest reported `0x10a` while the host
reports `0x107` (7 banks plus `MCG_CTL_P`). The patch reads the host value
at module init and returns it from `get_msr_mce`.

The internal count is deliberately left alone: the MCE bank arrays and the
`MCi_CTL` writes are sized from it, and shrinking it makes QEMU abort with
`kvm_buf_set_msrs: Assertion 'ret == cpu->kvm_msr_buf->nmsrs' failed` because
its writes for banks 7-9 are then rejected. Only the value the guest reads
is corrected.

Verified with the `kvm_msr` tracepoint on `ecx == 0x179`: every boot read
returns `0x107`. Note the trace prints the MSR in hex without a `0x` prefix
(`msr_read 179 = 0x107`), and reloading `kvm.ko` resets tracefs, so the
filter has to be armed after the module load.

## Nested CPUID and #DB

`patches/Kernel/kvm-native-leaf0-and-db.mypatch`. Two exits have to be
answered in L0 once the guest runs its own hypervisor, and they are
independent: fixing either one alone leaves the score at 1/83.

### CPUID leaf 0

VMAware times `CPUID` with `eax = 0` against an `lfence` fence, using a
counter incremented by a second thread, and compares the ratio against 200
when `hyper_x() == HYPERV_HOST`. With VBS on, every CPUID was forwarded
L0 -> L1 -> L0. Leaf 0 is invariant — the highest basic leaf and the vendor
string, neither of which L1 can alter — so L0 answers it and re-enters the
guest through `EXIT_FASTPATH_REENTER_GUEST`.

| `svm_cpuid_leaf0_native` | where it is answered | ratio (trimmed mean) |
|---|---|---|
| `N` | forwarded to L1 | 909.6 |
| `Y` | `svm_handle_exit()` | 182.8 |
| `Y` | exit fastpath, re-enter | 79.8 (best-of-5: 109.0) |

The fastpath also skips `kvm_emulate_cpuid()`, which would otherwise run
`get_rflags()`, the PMU retirement accounting and a fresh CPUID lookup.

### #DB

VMAware's second branch compares `best_db_l / best_api_l` against 2.5, where
the numerator is a real hardware `#DB` (`execute_db()` sets TF and runs a
`nop`). L1 intercepts `#DB` for the partitions it runs, so every single-step
took the same L0 -> L1 -> L0 round trip. `svm_native_db` clears that one bit
from L1's exception bitmap when it is copied into the nested VMCB; the rest
of the bitmap is honoured as given. This is the change that takes the VBS
profiles from 1/83 to 0/83.

Both knobs are writable at runtime and applied on the next VMRUN:

```bash
echo N > /sys/module/kvm_amd/parameters/svm_cpuid_leaf0_native
echo N > /sys/module/kvm_amd/parameters/svm_native_db
```

## Operational notes

- Repeated hard destroys leave the NTFS volume dirty; the next boot spends
  minutes in repair and never reaches WinRM. Use `shutdown /s` before a
  module swap.
- `virsh shutdown` **suspends** this guest; `shutdown /s` from inside or
  `virsh destroy` are the working paths.
- Stock KVM is restored by `modprobe kvm_amd` after `rmmod`; the installed
  `.zst` is untouched, so a host reboot also restores it.
