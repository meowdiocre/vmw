# ACPI tables

`steps/qemu.py` reads the host's Fixed ACPI Description Table (FADT) at
`/sys/firmware/acpi/tables/FACP`. It copies the OEM ID, OEM table ID,
creator ID, and power-management profile into the guest's ACPI tables.
QEMU can add `fake_battery.aml` and `spoofed_devices.aml` with `-acpitable`.

See [Firmware identity strings](../firmware/identity-strings.md) for
the values that OVMF shares with QEMU.

## Bare-metal AML patches

The current-main `firmware` check scans the guest's DSDT for QEMU AML
signatures. The DSDT now mirrors the host's sleep states
(`_S3 {3,3}`, `_S4 {4,4}`, `_S5 {5,5}`) and hides QEMU-only helper names:
the `ACPI0006` GPE HID, `EDSM`, `IQST`/`IQCR`/`PRR0`/`PRRI`, the TPM
`TPP2`/`TPP3`/`TPFN` internals, the PNP0C01/MCFG DRAM device, and the
PIRQ `{5,10,11}` descriptor.

See [FIRMWARE](../detection/firmware.md) for the signature table, the
seven patch files, and the verified result.
