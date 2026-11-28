# VBS, HVCI and CPUID passthrough profiles

Two profiles. Pick one before you start the guest.

| Profile | VBS | HVCI | Hyper-V role | Guest runs on |
|---|---|---|---|---|
| `full` | on | on | installed | its own L1 hypervisor |
| `baremetal` | off | off | removed | KVM directly, CPUID passes through |

```bash
sudo scripts/hvci_profile.sh full
sudo scripts/hvci_profile.sh baremetal
```

The script stops the domain, edits the `SYSTEM` hive offline, and starts it
again. It writes the hive value and BCD element `25000020` together, because
neither one stops the hypervisor alone.

`baremetal` also clears two values from inside the guest:

```powershell
bcdedit /set {current} hypervisorlaunchtype Off
bcdedit /set {current} vsmlaunchtype Off
shutdown /r /t 3 /f
```

Restart Windows from inside. A `virsh destroy` seconds later loses the write,
because the BCD lives on the vfat ESP and isn't flushed yet.

## What VMAware reports

Guest is Win11 26200 on 16 vCPUs, host is a 5800H. Run VMAware in the
interactive session, never over WinRM.

| Profile | KVM | VMAware |
|---|---|---|
| `full` | stock | 1/83 |
| `baremetal`, `svm_native_cpuid=N` | patched | 2/83 |
| `baremetal`, `svm_native_cpuid=Y` | patched | 0/83, 0% |
| `full` | patched | 0/83, 0% |

The `full` guest reports `VBSStatus=2`, `ServicesRunning=2` and
`HypervisorPresent=True` while scoring 0/83. Neither feature is off.

None of this changes Vanguard's mind. `vgk` returns `0xC0000365` in every
configuration above. Its load window is about 5 s of `START_PENDING`, and a
task query inside that window returns `267009`, not success.

`scripts/vgk_status.sh` reports whether the driver actually loaded, and that is
the only score that counts:

```console
$ scripts/vgk_status.sh
vgk: STOPPED, win32 exit 31
the loader refused it (ERROR_GEN_FAILURE)
vgc: STOPPED
```

`vgk` is `BOOT_START` with `ErrorControl` set to `IGNORE`. A refused load
therefore leaves nothing in the event log. The stopped service is the whole
signal, and it is there on every profile. A guest that scores 0 of 83 and a
guest that loads `vgk` are two different things.

## Kernel patches

Two patches cover the CPUID and `#DB` paths. Both expose writable module
parameters. Write a parameter and the next VMRUN picks it up. No reboot, no
module reload.

### `kvm-native-cpuid-passthrough.mypatch`

`svm_native_cpuid=Y` clears the CPUID intercept. The guest runs CPUID on the
physical CPU, so the surface matches the host bit for bit. Leaf `1:ECX[31]`
reads 0.

The same patch lets unknown MSR access fall through to hardware, accepts every
`MSR_K8_HWCR` bit, relaxes `MTRRphysMask` validation, drops the XCR0 and XSS
checks, clears `INTERCEPT_RDPRU`, and reports the host `MCG_CAP`.

Three of those are load-bearing:

- Windows writes bit 30 of `MSR_K8_HWCR` at boot. Upstream KVM rejects
  anything outside `BIT(18)|BIT(24)`, and the guest hangs with
  `Unhandled WRMSR(0xc0010015)`.
- `MCG_CAP` is corrected for the guest read only. Shrink the internal bank
  count and QEMU aborts on its `MCi_CTL` writes.
- `INTERCEPT_RDPRU` is set after `INTERCEPT_XSETBV`, and `DB_VECTOR` after
  `UD_VECTOR`. A clear placed earlier in the block gets overwritten without a
  word.

### `kvm-native-leaf0-and-db.mypatch`

A guest with its own hypervisor pays an L0 to L1 round trip for every CPUID
and every `#DB`. VMAware measures both, so each needs its own fix.

| Parameter | What it does |
|---|---|
| `svm_cpuid_leaf0_native` | Answers leaf 0 in L0 and re-enters the guest. Leaf 0 never changes, so L1 has nothing to add. |
| `svm_native_db` | Clears L1's `#DB` intercept when its exception bitmap is copied into the nested VMCB. |

Fix the CPUID path alone and VMAware still reports 1/83. The `#DB` path is
what takes the VBS profiles to 0/83.

## Traps

- A hard destroy leaves the NTFS volume dirty. The next boot spends minutes in
  repair and never reaches WinRM. Run `shutdown /s` before a module swap.
- `virsh shutdown` suspends this guest instead of stopping it. Use
  `shutdown /s` from inside, or `virsh destroy`.
- `kvm-amd.ko` needs `ccp` loaded first, and `modprobe -r kvm_amd` can drop
  it. Run `modprobe ccp` before every `insmod`.
- A host reboot puts stock KVM back. Load `kvm.ko` and `kvm-amd.ko` again.
- The hypervisor can still start with `hypervisorlaunchtype=0` and VBS off in
  the hive. Rename `hvix64.exe` and `hvax64.exe` in `C:\Windows\System32` if
  you need it gone.
