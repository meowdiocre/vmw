# Hyper-V host classification

VMAware calls `util::hyper_x()` first. The result determines which
checks run and how they interpret the guest. KVM is the outer hypervisor
(L0), and Hyper-V runs inside the Windows guest (L1).

## Classification inputs

If the vendor string in CPUID leaf `0x40000100` contains `KVM`, the
result is `HYPERV_ENLIGHTENMENT` with brand `QEMU_KVM_HYPERV`. VMAware
does not apply the host exemptions. See [Hypervisor string](../qemu/hypervisor-string.md).

For `HYPERV_HOST`, VMAware requires:

- `Hv#1` (`0x31237648`) in leaf `0x40000001`.
- EBX bit 0 set in leaf `0x40000003`.
- Guest level 0 in leaf `0x40000006` (EAX bits 10–13).
- The `HalH` tag from `NtQuerySystemInformation(0x16)`.
- Hyper-V events in the TPM measured-boot log.

VMAware combines the `KVM` and `HYPERV` results into the brand
`KVM Hyper-V Enlightenment`. If a behavior check still reports `KVM`,
clearing the CPUID signature alone does not remove that part of the result.

## What the host traced

L1 Hyper-V handles the exceptions and VM exits exercised by the CPU
behavior checks. The host tracepoint `kvm:kvm_exit` recorded `vmrun`,
`hlt`, `npf`, `msr`, and `hypercall` exits. Every `hypercall` exit used
the L1 hypercall-page address (`0xfffff8…`). None used a user-mode stub
address.

See the [detection index](index.md) for how each check handles this state.
