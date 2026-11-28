# TPM (libtpms / swtpm)

The virtual Trusted Platform Module (TPM) reports its identity in two
places. `libtpms` supplies the vendor values, and `swtpm` supplies the
certificates. Changing one does not change the other.

## Modeled TPM probes

The modeled Vanguard-style assessment covers the ACPI TPM2 table,
TPM interface registers, the endorsement key (EK) certificate chain,
and platform configuration registers (PCRs). The test guest uses a
command response buffer (CRB), so the register results apply to CRB
only. The assessment does not report a separate PCR result.

## Topics

- [Vendor identity](vendor-identity.md): `libtpms` defaults, build, and Windows checks.
- [EK certificates](ek-certificates.md): certificate creation, chain evidence, the swtpm-detector result, and BitLocker recovery risk.
- [ACPI TPM2 table](acpi-table.md): guest table fields and comparison with the host.
- [CRB MMIO](crb-mmio.md): why an all-ones register value does not distinguish this guest from the host.
