# ACPI TPM2 table

`build_tpm2()` in `hw/acpi/aml-build.c` copies `oem_id` and `oem_table_id`
from the machine definition. With the ACPI identity patch
(`ACPI_BUILD_APPNAME6/8`), the guest's OEM ID and OEM table ID match
the host values. In the recorded test, the table had a valid checksum.
It reported PlatformClass 0, StartMethod CRB (7), and ControlArea `0xFED40000`.
