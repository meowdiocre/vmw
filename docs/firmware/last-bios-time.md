# Last BIOS time

Stock OVMF does not include the Firmware Performance Data Table (FPDT)
module. As a result, Task Manager shows a BIOS time of 0.0.

To include the module, add this line to the ACPI section of
`OvmfPkg/OvmfPkgX64.dsc`:

```
MdeModulePkg/Universal/Acpi/FirmwarePerformanceDataTableDxe/FirmwarePerformanceDxe.inf
```

Implementation:
`MdeModulePkg/Universal/Acpi/FirmwarePerformanceDataTableDxe/FirmwarePerformanceDxe.c`.
