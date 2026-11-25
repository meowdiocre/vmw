# Identity strings

`_rewrite_metadata()` in `steps/edk2.py` copies firmware identity
values from the host. The firmware and QEMU's ACPI tables then report
the same identifiers. The guest can read the firmware vendor from the
EFI system table, where stock firmware reports `EDK II`.

| PCD | Lab value | Source |
|---|---|---|
| `PcdFirmwareVendor` | `L"LENOVO"` | `/sys/class/dmi/id/bios_vendor` |
| `PcdFirmwareVersionString` | `L"HHCN23WW"` | `bios_version` |
| `PcdFirmwareReleaseDateString` | `L"11/08/2021"` | `bios_date` |
| `PcdFirmwareRevision` | `0x10017` | `bios_release` 1.23 |
| `PcdAcpiDefaultOemId` | `"LENOVO"` | FADT offset 10, 6 bytes |
| `PcdAcpiDefaultOemTableId` | `0x20202031302d4243` | FADT offset 16 (`CB-01   `) |
| `PcdAcpiDefaultOemRevision` | `0x1` | FADT offset 24 |
| `PcdAcpiDefaultCreatorId` | `0x49504341` | FADT offset 28 (`ACPI`) |
| `PcdAcpiDefaultCreatorRevision` | `0x40000` | FADT offset 32 |

`steps/qemu.py` writes the same OEM ID and OEM table ID to `aml-build.c`.

## `PcdAcpiDefaultOemId` quoting

`PcdAcpiDefaultOemId` is a `VOID*` field and needs a quoted value.
This `sed` example replaces `"INTEL "` with the host OEM ID and
keeps the quotes:

```sed
s@(PcdAcpiDefaultOemId)\|"INTEL "\|@\1|"'"$OEMID"'"|@
```

`_rewrite_metadata()` stops if it cannot read the host FADT or the OEM
ID is not exactly 6 bytes.
