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
| `kvm-hypercall-stealth.mypatch` | Changes how KVM handles hypercall instructions. See [KVM_INTERCEPTION](../detection/kvm-interception.md). |
| `amd702.mypatch` | The test configuration did not apply this patch. VBS worked without it. |
