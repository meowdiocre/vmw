# Kernel

The host uses Linux 7.0.14 TKG from `src/linux-tkg`, built with
`_processor_opt="native"`. See [Build and verify the kernel](build.md)
for installation and checks.

## Patch set

TKG applies `*.mypatch` files from `src/linux-tkg/linux70-tkg-userpatches/`
during `prepare()`. The main copies of the patches live in `patches/Kernel/`.

| Patch | Purpose |
|---|---|
| `msr_vm_ignne.mypatch` | Stores `MSR_VM_IGNNE` (`0xc0010115`) so Hyper-V can read it back during startup. |
| `tsc-directsync-0…5` | Keeps host clocks in sync for nested Hyper-V. See [TSC synchronization](tsc.md). |
| `kvm-hypercall-stealth.mypatch` | Raises `#UD` for a hypercall from ring 3, as bare metal does. See [KVM_INTERCEPTION](../detection/kvm-interception.md). |
| `kvm-hide-pv-msrs.mypatch` | Hides KVM's paravirt MSR range (`0x4b564d00` to `07`). Real Hyper-V raises `#GP` there. |
| `kvm-native-cpuid-passthrough.mypatch` | Native CPUID and MSR passthrough, with a runtime switch. See [VBS and HVCI profiles](../qemu/hvci-profiles.md). |
| `kvm-native-leaf0-and-db.mypatch` | Answers nested CPUID leaf 0 and `#DB` in L0. See [VBS and HVCI profiles](../qemu/hvci-profiles.md). |
| `kvm-vgk-read-trace.mypatch` | Diagnostic only: logs guest-physical reads in a tracked range. Not for a normal build. |
| `amd702.mypatch` | AMD family and model override, plus P-state MSR passthrough. |
| `intel702.mypatch` | Intel counterpart, plus TSC multiplier recalibration on CPUID exits. |

All of these expose writable module parameters. Write one and the next VMRUN
picks it up, so a mode change needs no reboot and no module reload.

```console
$ cat /sys/module/kvm_amd/parameters/svm_native_cpuid
$ cat /sys/module/kvm_amd/parameters/svm_cpuid_leaf0_native
$ cat /sys/module/kvm_amd/parameters/svm_native_db
```
