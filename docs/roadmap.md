# Roadmap

What VMAware has said, and what's left to try.

## Results

| Date | Session | Detections | What changed |
|---|---|---|---|
| 2026-11-25 | 1 | 9/84 | Start point, VMAware 2.8.2 |
| 2026-11-25 | 1 | 1/84 | CPUID work. `KVM_INTERCEPTION` left, which is its own false positive |
| 2026-11-25 | 1 | 1/83 | Current main. `firmware` and `timing anomalies` |
| 2026-11-25 | 1 | 1/83 | QEMU ACPI/AML patches. Only `timing anomalies` left |
| 2026-11-29 | 1 | 0/83 | `baremetal`, native CPUID |
| 2026-11-29 | 1 | 0/83 | `full`, VBS and HVCI on, leaf 0 and `#DB` answered in L0 |

The 2.8.2 binary claims 2.8.1. Its SHA-256 is
`bc5954ec5c87f0490915a7b7141bbc0ca9a317ccc9c89cf0bdc2f75445987c7`.
The current-main runs used `vmaware_372_6ce5cccf506c.exe` from CI run
45031915216, dated 2026-11-22.

Run it in the [Windows console](operations/vmaware.md). Over WinRM you get a
false positive on [GPU_CAPABILITIES](detection/gpu-capabilities.md).

`KVM_INTERCEPTION` in 2.8.2 is a false positive. The guest's `VMCALL` raises a
read fault, not KVM's write fault inside the instruction. Details in
[KVM_INTERCEPTION](detection/kvm-interception.md).

The [FIRMWARE](detection/firmware.md) check is why `patches/QEMU/` holds seven
AML patches.

## Other gates

The table above is VMAware only. Two other checks matter more.

`scripts/vgk_status.sh` reports whether Vanguard's driver loaded. It doesn't.
`vgk` sits `STOPPED` with the loader error on every profile. See
[security profiles](qemu/hvci-profiles.md).

[swtpm-detector][swtpmd] is the other. It rejects this guest at the EK chain
until `scripts/tpm_verify.sh --trust-ca` installs the signing CA as a guest
root. After that both profiles pass. See
[EK certificates](tpm/ek-certificates.md).

[swtpmd]: https://github.com/NotRequiem/swtpm-detector

## Still open

1. Does Vanguard look at the TPM and ACPI probes at all? The
   [CRB register test](tpm/crb-mmio.md) flags a real AMD firmware TPM too.
2. Keep the patches and their checksums in `patches/`. The build reads them
   from `linux70-tkg-userpatches/`, which is a working copy and ignored.
