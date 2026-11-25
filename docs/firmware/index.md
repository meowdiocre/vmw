# Firmware (EDK2 / OVMF)

OVMF is the UEFI firmware that the guest boots. `steps/edk2.py`
clones EDK2, applies the AMD or Intel patch, and builds OVMF.
The patches are `patches/EDK2/AMD-edk2-stable202605.patch` and
`patches/EDK2/Intel-edk2-stable202605.patch`.

See [Measured boot](measured-boot.md), [Boot logo](boot-logo.md),
and [Identity strings](identity-strings.md) for what the guest reads.

## Build

```bash
build -a X64 -p OvmfPkg/OvmfPkgX64.dsc -b RELEASE -t GCC -n 0 -s \
  --define SECURE_BOOT_ENABLE=TRUE \
  --define SMM_REQUIRE=TRUE \
  --define TPM1_ENABLE=TRUE \
  --define TPM2_ENABLE=TRUE
```

The domain XML enables System Management Mode (SMM) and a TPM 2.0 device:

```xml
<features>
  <smm state="on"/>
</features>
...
<tpm model="tpm-crb">
  <backend type="emulator" version="2.0"/>
</tpm>
```

The distribution's `edk2-ovmf` package puts templates in
`/usr/share/edk2/x64/`. VMW builds its own image and installs it in
`/opt/vmw/firmware/` so the guest uses the patched firmware.

## Boot logo BMP rules

`steps/edk2.py` checks a custom logo before it copies the file into EDK2.
The file must meet these BMP requirements:

- The header is at least 54 bytes.
- Bytes `0`–`1` are `0x42 0x4D` (`BM`).
- Bit depth is `1`, `4`, `8`, or `24`.
- Compression is `0`.
- Width and height are 65535 or less.

Source:
[`GenC.py#L1892`](https://github.com/tianocore/edk2/blob/master/BaseTools/Source/Python/AutoGen/GenC.py#L1892)

## Secure Boot key enrollment

`_install_firmware()` in `steps/edk2.py` reads the host's EFI keys from
`/sys/firmware/efi/efivars/` and writes them to JSON. It then copies
the keys into the guest's `.fd` file with `virt-fw-vars --set-json`.

Microsoft's [secureboot_objects](https://github.com/microsoft/secureboot_objects)
repository provides the published Secure Boot files. `PreSignedObjects`
contains the PK, KEK, and DB `.der` certificates. `PostSignedObjects`
contains [`DBXUpdate.bin`](https://github.com/microsoft/secureboot_objects/blob/main/PostSignedObjects/DBX/amd64/DBXUpdate.bin).

EDK2's own enrollment app:
[`EnrollDefaultKeys`](https://github.com/tianocore/edk2/tree/master/OvmfPkg#readme)
(`OvmfPkg/EnrollDefaultKeys/EnrollDefaultKeys.{c,h,inf}`).

Tooling:
[UEFI variable store](https://www.qemu.org/docs/master/interop/qemu-qmp-ref.html#uefi-variable-store),
[`virt-fw-vars` man page](https://man.archlinux.org/man/extra/virt-firmware/virt-fw-vars.1.en),
[`efijson.py`](https://gitlab.com/kraxel/virt-firmware/-/blob/master/virt/firmware/efi/efijson.py)

## "Last BIOS time: 0.0"

Stock OVMF does not include the Firmware Performance Data Table (FPDT)
module, so Task Manager shows a BIOS time of 0.0. To include the module,
add this line to the ACPI section of `OvmfPkg/OvmfPkgX64.dsc`:

```
MdeModulePkg/Universal/Acpi/FirmwarePerformanceDataTableDxe/FirmwarePerformanceDxe.inf
```

Implementation:
`MdeModulePkg/Universal/Acpi/FirmwarePerformanceDataTableDxe/FirmwarePerformanceDxe.c`.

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

## Host paths

| What | Where |
|---|---|
| Writable NVRAM generated per domain | `/var/lib/libvirt/qemu/nvram` |
| Disk images | `/var/lib/libvirt/images/` |
| Built firmware | `/opt/vmw/firmware/` |
