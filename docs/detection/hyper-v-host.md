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

## Verified fix: guest level 1 → 0 (2026-11-28)

Measured on the live guest: leaf `0x40000006` EAX `0x081204AE` gives
EAX bits 10–13 = 1, so `is_hyperv_nested()` returned true and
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

The remaining detection is `timing anomalies`. Its prescribed remedy is
already in place here: vCPUs pinned one per physical core plus their SMT
siblings, and the host governor is `performance` on all 16 CPUs.

It is also not a pinning problem. The check has two verdicts, and the one
that fires is the CPUID one: `timer()` raises the threshold to 200 under
`HYPERV_HOST` and compares CPUID latency against a reference instruction
on the same core. Measured here, `CPUID1_AVG=20120` against
`RDTSCP_PAIR_AVG=55` gives a ratio of **366**, so it fails by a wide
margin. The host itself measures 133/54 = 2.46, so each CPUID costs about
6.3 µs in the guest — an L1 Hyper-V intercept that traps to L0 KVM and
round-trips through QEMU userspace. Clearing it needs in-kernel CPUID
handling, not a domain setting. The second verdict, `#DB` against
`ZwRaiseException` at a ratio of 2.5, is not what fires.

## Benchmark hygiene

Run VMAware in the interactive session (session 1), not over WinRM. In
session 0 `gpu_capabilities()` opens a service desktop whose display
driver lacks `CM_GAMMA_RAMP`, so `virtual GPUs` reports detected and the
count is off by one. The interactive token is also filtered, so a
scheduled task's batch file must write under `C:\Users\vmw\`, not `C:\`.
