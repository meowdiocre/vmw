# VBS, HVCI and CPUID passthrough profiles

| Profile | VBS | HVCI | Hyper-V role | Guest runs on |
|---|---|---|---|---|
| `full` | on | on | installed | its own L1 hypervisor |
| `baremetal` | off | off | removed | KVM directly, CPUID passes through |

```bash
sudo scripts/hvci_profile.sh full       # VBS + HVCI + Hyper-V
sudo scripts/hvci_profile.sh baremetal  # everything off
```

The script stops the domain, edits the `SYSTEM` hive offline and restarts it.
The hypervisor is gated by the hive (`EnableVirtualizationBasedSecurity`) **and**
BCD element `25000020`; the script writes both, because neither alone stops it.

`baremetal` also clears the guest's own BCD values:

```powershell
bcdedit /set {current} hypervisorlaunchtype Off
bcdedit /set {current} vsmlaunchtype Off
shutdown /r /t 3 /f
```

A `virsh destroy` right after `bcdedit` loses the write: the BCD lives on the
vfat ESP and is not flushed.

## Measured

Guest: Win11 26200, 16 vCPU, host 5800H (Zen3), Vanguard 1.19.3-24. VMAware
runs in the interactive session, never over WinRM.

| Profile | KVM | VMAware |
|---|---|---|
| `full` | stock | 1/83 |
| `baremetal`, `svm_native_cpuid=N` | patched | 2/83 |
| `baremetal`, `svm_native_cpuid=Y` | patched | **0/83, 0%** |
| `full` | patched | **0/83, 0%** |

With `full` the guest reports `VBSStatus=2`, `ServicesRunning=2` and
`HypervisorPresent=True`, so 0/83 does not depend on turning either feature off.

No profile changes the driver's verdict: `vgk` returns `0xC0000365` in every
configuration. Its load window is ~5 s of `START_PENDING`; a task query inside
that window returns `267009` (`SCHED_S_TASK_RUNNING`), not success.

## Kernel patches

Each exposes writable module parameters applied on the next VMRUN, so a mode
change needs no reboot and no module reload.

### `kvm-native-cpuid-passthrough.mypatch`

`svm_native_cpuid=Y` clears the CPUID intercept: the guest executes CPUID on the
physical CPU and the surface matches the host bit for bit, including
`1:ECX[31]` (hypervisor bit) reading 0.

The patch also passes unknown MSR access through to hardware, accepts every
`MSR_K8_HWCR` bit, relaxes `MTRRphysMask` validation, drops the XCR0/XSS
capability checks, clears `INTERCEPT_RDPRU` and reports the host `MCG_CAP`.

- `MSR_K8_HWCR` is required: Windows writes bit 30 at boot and upstream KVM
  rejects anything outside `BIT(18)|BIT(24)`, which hangs the guest with
  `Unhandled WRMSR(0xc0010015)` and no network.
- `MCG_CAP` is corrected for the guest read only. The internal bank count stays
  at `KVM_MAX_MCE_BANKS`; shrinking it makes QEMU abort on its `MCi_CTL` writes.
- `INTERCEPT_RDPRU` is set after `INTERCEPT_XSETBV`, and `DB_VECTOR` after
  `UD_VECTOR`. A clear placed earlier in the block is silently overwritten.

### `kvm-native-leaf0-and-db.mypatch`

A guest running its own hypervisor pays an L0 -> L1 -> L0 round trip for every
CPUID and every `#DB`. Both are measured separately, so each needs its own fix:

| Parameter | Effect |
|---|---|
| `svm_cpuid_leaf0_native` | leaf 0 (max leaf + vendor string, invariant) is answered in L0 and the guest re-entered, instead of forwarding the exit |
| `svm_native_db` | L1's `#DB` intercept is cleared when its exception bitmap is copied into the nested VMCB |

```bash
echo N > /sys/module/kvm_amd/parameters/svm_cpuid_leaf0_native
echo N > /sys/module/kvm_amd/parameters/svm_native_db
```

Fixing only the CPUID path leaves VMAware at 1/83; the `#DB` path is what takes
the VBS profiles to 0/83.

## Operational notes

- Repeated hard destroys leave the NTFS volume dirty; the next boot spends
  minutes in repair and never reaches WinRM. Use `shutdown /s` before a module
  swap.
- The hypervisor can still launch with `hypervisorlaunchtype=0` and VBS off in
  the hive. Renaming `hvix64.exe` and `hvax64.exe` in `C:\Windows\System32` is
  the only reliable gate.
- `virsh shutdown` **suspends** this guest. Use `shutdown /s` from inside or
  `virsh destroy`.
- `kvm-amd.ko` needs `ccp` loaded first, and `modprobe -r kvm_amd` can drop it:
  `modprobe ccp` before every `insmod`.
- A host reboot restores stock KVM; re-`insmod` both `kvm.ko` and `kvm-amd.ko`.
