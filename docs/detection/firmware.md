# FIRMWARE

Current-main VMAware (`VM::FIRMWARE`) scans the DSDT, every ACPI table,
and the SMBIOS (`RSMB`) for QEMU AML and identifier signatures. The 2.8.2
release only scanned the SMBIOS, so it did not report this check.

## Signatures the guest carried

The guest's QEMU DSDT (6339 bytes) exposed these QEMU-only constructs.
The host's 102623-byte Legion 5 DSDT exposes none of them.

| Construct | QEMU DSDT | Host DSDT |
|---|---|---|
| `Name(_S5, Package(4){0,0,0,0})` | zeroed SLP_TYP | `{0x05,0x05,0}` |
| `Name(_HID, "ACPI0006")` in `\_GPE` | present | absent |
| `EDSM` method + device-labeling UUID | present | absent |
| PIRQ `_PRS` IRQs `{5,10,11}` + opregion | present | different IRQ set |
| `PNP0C01` "MCFG" DRAM device | present | absent |
| `IQST`/`IQCR`/`PRR0`/`PRRI` helpers | present | absent |
| `TPP2`/`TPP3`/`TPFN` TPM PPI | present | absent |

`MSFT0101` stays: the TPM device identity is required by BitLocker.

## Patches

- `patches/QEMU/acpi-baremetal-sleep-states-v11.0.3.patch`:
  `_S3 {3,3}`, `_S4 {4,4}`, `_S5 {5,5}` matching the host. The PM1
  writer accepts SLP_TYP 3 (suspend) and 5 (shutdown).
- `patches/QEMU/acpi-drop-gpe-acpi0006-v11.0.3.patch`: removes the GPE
  block HID.
- `patches/QEMU/acpi-real-pirq-irq-set-v11.0.3.patch`: uses the host's
  PRS1 mask `{3,5,6,10,11}`.
- `patches/QEMU/acpi-drop-mcfg-pnp0c01-v11.0.3.patch`: removes the q35
  DRAM device.
- `patches/QEMU/acpi-hide-edsm-v11.0.3.patch`: renames `EDSM` to `ZDSM`
  and updates the internal caller.
- `patches/QEMU/acpi-hide-iqst-prr0-v11.0.3.patch`: renames the
  interrupt-query helpers.
- `patches/QEMU/acpi-hide-tpm-ppi-v11.0.3.patch`: renames the TPM PPI
  internals.

All seven are applied to `src/v11.0.3`. Checksums are tracked in
`patches/checksums.sha256`.

## Verified result

Current-main CI build (`vmaware_372`, run 45031915216, 2026-11-22) in the
interactive session:

```
[NOT DETECTED] Checking firmware...
VM detections: 1/83
===== CONCLUSION: Running on bare metal =====
```

The timing check was the last one left, and it's clean now. See
[Timing](timing.md).
