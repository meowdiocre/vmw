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
- Guest level 0 in leaf `0x40000006` (EAX bits 10 to 13).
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

## Verified fix: guest level 1 → 0 (2026-11-28)

Measured on the live guest: leaf `0x40000006` EAX `0x081204AE` gives
EAX bits 10 to 13 = 1, so `is_hyperv_nested()` returned true and
`hyper_x()` returned `HYPERV_NESTED_VM`. That branch is evaluated before
the root-partition test, so the `HalH` and measured-boot conditions were
never reached and no exemption applied. Eight checks fired.

The level was 1 because the domain XML advertised a parent hypervisor to
Windows: `<feature policy='require' name='hypervisor'/>` forced CPUID
leaf 1 ECX bit 31 on, and `<hyperv mode='custom'>` made KVM publish
Hyper-V leaves, so L1 Hyper-V classified itself as nested.

Removing three things fixed it:

- `<hyperv mode='custom'><relaxed state='on'/></hyperv>` from `<features>`
- `<feature policy='require' name='hypervisor'/>` from `<cpu>`
- both `<timer name='hypervclock' present='yes'/>` entries (`hypervclock`
  requires `hv-time`)

After the change leaf `0x40000006` EAX reads `0x081200AE` (level 0), and
the Hyper-V leaves are still present (`Microsoft Hv`, max `0x4000000C`,
root bit set) because VBS's own Hyper-V now supplies them as a root
partition. `VBS_Status=2 Running=2 Configured=2` and Secure Boot stayed
on. VMAware current-main went from 8/83 to **1/83**, `VM likeliness`
100% → 45%, conclusion "Running on bare metal".

The last detection was `timing anomalies`. It has two verdicts: CPUID
latency against a fence instruction, and `#DB` against `ZwRaiseException`.
With VBS on, both exits go L0 to L1 and back, and each needs its own fix.
Answering them in L0 takes the guest to **0/83**. See [Timing](timing.md)
and [VBS and HVCI profiles](../qemu/hvci-profiles.md).

The prescribed remedy is in place either way: vCPUs are pinned one per
physical core plus its SMT sibling, and the host governor is `performance`
on all 16 CPUs.

## Benchmark hygiene

Run VMAware in the interactive session (session 1), not over WinRM. In
session 0 `gpu_capabilities()` opens a service desktop whose display
driver lacks `CM_GAMMA_RAMP`, so `virtual GPUs` reports detected and the
count is off by one. The interactive token is also filtered, so a
scheduled task's batch file must write under `C:\Users\vmw\`, not `C:\`.
