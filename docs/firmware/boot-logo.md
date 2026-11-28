# BOOT_LOGO

VMAware hashes the boot logo that Windows reports. It compares the
result with the known TianoCore and Hyper-V logos:

```c
switch (hash) {
    case 0x110350C5: return core::add(brand_enum::QEMU);   /* TianoCore EDK2 */
    case 0x87c39681: return core::add(brand_enum::HYPERV);
    default:         return false;
}
```

## Fix

`steps/edk2.py` replaces `MdeModulePkg/Logo/Logo.bmp` before the build.
When you select the host logo, the build reads the Boot Graphics
Resource Table (BGRT) image at `/sys/firmware/acpi/bgrt/image`.

## The hash is not taken over the file

At boot, OVMF can change the dimensions and color depth of `Logo.bmp`.
`NtQuerySystemInformation` (`SystemBootLogoInformation`, class 140)
returns the resulting BGRT bitmap.

To check a new logo, boot the guest and run VMAware again. Hashing the
source file does not tell you which hash VMAware will see.

## Boot logo BMP rules

`steps/edk2.py` checks a custom logo before it copies the file into EDK2.
The file must meet these BMP requirements:

- The header is at least 54 bytes.
- Bytes `0` and `1` are `0x42 0x4D` (`BM`).
- Bit depth is `1`, `4`, `8`, or `24`.
- Compression is `0`.
- Width and height are 65535 or less.

Source:
[`GenC.py#L1892`](https://github.com/tianocore/edk2/blob/master/BaseTools/Source/Python/AutoGen/GenC.py#L1892)
