# Identity strings

`_rewrite_metadata()` in `steps/edk2.py` copies firmware identity
values from the host. The firmware and QEMU's ACPI tables then report
the same identifiers. The guest can read the firmware vendor from the
EFI system table, where stock firmware reports `EDK II`.

| PCD | Host source |
|---|---|
| `PcdFirmwareVendor` | `/sys/class/dmi/id/bios_vendor` |
| `PcdFirmwareVersionString` | `/sys/class/dmi/id/bios_version` |
| `PcdFirmwareReleaseDateString` | `/sys/class/dmi/id/bios_date` |
| `PcdFirmwareRevision` | `/sys/class/dmi/id/bios_release` |
| `PcdAcpiDefaultOemId` | FADT offset 10, 6 bytes |
| `PcdAcpiDefaultOemTableId` | FADT offset 16, 8 bytes |
| `PcdAcpiDefaultOemRevision` | FADT offset 24 |
| `PcdAcpiDefaultCreatorId` | FADT offset 28 |
| `PcdAcpiDefaultCreatorRevision` | FADT offset 32 |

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
