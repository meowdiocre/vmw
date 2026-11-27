# SMBIOS identity

`_spoof_smbios()` in `steps/qemu.py` builds the guest's SMBIOS data from
host DMI data with `resources/scripts/Linux/SMBIOS.py`. The reported
manufacturer depends on the host. In the recorded test, VMAware accepted
the manufacturer when it evaluated
[power capabilities](power-capabilities.md).

## The blob is the structure table only

`-smbios file=` takes the SMBIOS **structure table** — the same bytes
`dmidecode --dump-bin` writes after the entry point. QEMU never reads an
entry point out of that file; it builds its own from the recorded BCD,
version and table length (`smbios_entry_add()` and
`smbios_entry_point_setup()` in `hw/smbios/smbios.c`) and hands it to the
guest separately from the structures. OVMF's `SmbiosPlatformDxe` installs
the structures one by one through `EFI_SMBIOS_PROTOCOL`, and
`MdeModulePkg/Universal/SmbiosDxe` publishes the entry point that Windows
actually reads.

The generator therefore must **not** concatenate
`/sys/firmware/dmi/tables/smbios_entry_point` with
`/sys/firmware/dmi/tables/DMI`. It reads `DMI` only.

## What a leading entry point breaks

With the host's 24-byte `_SM3_` entry point at offset 0, QEMU read the
anchor bytes as a structure of type `0x5f` (`_`), so the real type 0 that
followed was consumed by that bogus record. Worse, `SmbiosDxe`'s published
entry point kept the blob's stale `StructureTableAddress` (`0xcb707000`)
and `MaximumStructureSize` (2551), because it only recomputes those fields
when the incoming `TableAddress` is zero. `mssmbios` then followed an
address that does not exist in the guest and parsed garbage, which showed
up as:

* `Win32_ComputerSystem.Model` = `CB-01___` — an ACPI OEM ID string, not
  an SMBIOS value
* `HKLM\HARDWARE\DESCRIPTION\System\BIOS` empty (`value_count=0`)
* `Win32_ComputerSystemProduct` returning zero instances
* empty `SystemFamily` and `SystemSKU`

## Verified result

`smbios.bin` is 2593 bytes, first structure `00 1a 0000` (type 0,
length 26, handle 0), last structure type 127. After the fix the guest
reports `Win32_ComputerSystemProduct` count 1, `Model` `82JW`, `Family`
`Legion 5 15ACH6`, and `HARDWARE\DESCRIPTION\System\BIOS` carries 16
values including `SystemSKU` = `LENOVO_MT_82JW_BU_idea_FM_Legion 5
15ACH6`. The guest's `RSMB` table length equals the blob length exactly,
so no entry point bytes reach Windows through the structure table.
