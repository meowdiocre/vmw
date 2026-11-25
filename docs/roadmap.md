# Roadmap

Recorded VMAware results and the checks still to run.

## Detection status

| Date | Session | Detections | Notes |
|---|---|---|---|
| 2026-11-25 | 1 | 9/84 | Before the CPUID changes (2.8.2) |
| 2026-11-25 | 1 | 1/84 | After the CPUID changes (2.8.2). Only `KVM_INTERCEPTION`, its any-AV false positive |
| 2026-11-25 | 1 | 1/83 | Current main (`vmaware_372`): `firmware` + `timing anomalies`; `KVM_INTERCEPTION` NOT DETECTED |
| 2026-11-25 | 1 | 1/83 | After the QEMU ACPI/AML patches: `firmware` NOT DETECTED, only `timing anomalies`. Conclusion: bare metal |

The 2.8.2 binary reports 2.8.1 and has SHA-256
`bc5954ec5c87f0490915a7b7141bbc0ca9a317ccc9c89cf0bdc2f75445987c7`.
The current-main run used `vmaware_372_6ce5cccf506c.exe` from CI run
45031915216 (2026-11-22).
Run VMAware in the [Windows console](operations/vmaware.md).
The WinRM test produced a false positive for
[GPU_CAPABILITIES](detection/gpu-capabilities.md).

`KVM_INTERCEPTION` is a 2.8.2 false positive: the guest's `VMCALL`
raises a synthetic read fault, not KVM's write fault inside the
instruction. See [KVM_INTERCEPTION](detection/kvm-interception.md).

The running `kvm.ko` contains both hypercall changes; the module was
re-verified with relocation-aware disassembly. See
[Kernel build and module checks](kernel/build.md).

The [FIRMWARE](detection/firmware.md) check drove seven QEMU AML patches
in `patches/QEMU/`, tracked in `patches/checksums.sha256`.
vCPUs are pinned 1:1 to distinct physical cores in the persistent domain
config.

## Next steps

1. Reduce the remaining `timing anomalies` detection. The nested VBS CPUID
   emulation cost dominates; see [Timing](detection/timing.md).
2. Check whether Vanguard uses the modeled TPM/ACPI probe. The
   [CRB register test](tpm/crb-mmio.md) flags a real AMD firmware TPM too.
3. Keep the tracked patches and their checksums in `patches/`. The build
   uses `linux70-tkg-userpatches/` as an ignored working copy.
