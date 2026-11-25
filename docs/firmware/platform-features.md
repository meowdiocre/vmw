# Firmware platform features

## MOR / MORLock

MOR stands for Memory Overwrite Request. These EDK2 references cover
the request and its lock:

- [OvmfPkg README, line 160](https://github.com/tianocore/edk2/blob/master/OvmfPkg/README#L160)
- [`MemoryOverwriteControl`](https://github.com/tianocore/edk2/tree/master/SecurityPkg/Tcg/MemoryOverwriteControl)
- [`MemoryOverwriteRequestControlLock`](https://github.com/tianocore/edk2/tree/master/SecurityPkg/Tcg/MemoryOverwriteRequestControlLock)

## OVMF TPM support

- [`OvmfPkgX64.dsc#L39`](https://github.com/tianocore/edk2/blob/master/OvmfPkg/OvmfPkgX64.dsc#L39)
- [`OvmfTpmDefines.dsc.inc`](https://github.com/tianocore/edk2/blob/master/OvmfPkg/Include/Dsc/OvmfTpmDefines.dsc.inc)

## Boot order variable

`OvmfPkg/Library/QemuBootOrderLib/QemuBootOrderLib.c` builds
`VMMBootOrderNNNN` with `L"BootOrder%04x"`.

## Specifications and GUIDs

- [UEFI specifications index](https://uefi.org/specifications)
- [ACPI 6.6](https://uefi.org/sites/default/files/resources/ACPI_Spec_6.6.pdf)
- [UEFI 2.11](https://uefi.org/sites/default/files/resources/UEFI_Spec_Final_2.11.pdf)

| Variable name | GUID |
|---|---|
| `EFI_GLOBAL_VARIABLE` | `8be4df61-93ca-11d2-aa0d-00e098032b8c` |
| `EFI_IMAGE_SECURITY_DATABASE_GUID` | `d719b2cb-3d3a-4596-a3bc-dad00e67656f` |
