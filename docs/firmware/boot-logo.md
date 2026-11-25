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
The lab uses the host's BGRT image at `/sys/firmware/acpi/bgrt/image`.
It is 505×98 pixels with 24 bits per pixel and no compression.
See [Firmware: boot logo BMP rules](index.md#boot-logo-bmp-rules).

## The hash is not taken over the file

At boot, OVMF can change the dimensions and color depth of `Logo.bmp`.
`NtQuerySystemInformation` (`SystemBootLogoInformation`, class 140)
returns the resulting BGRT bitmap.

To check a new logo, boot the guest and run VMAware again. Hashing the
source file does not tell you which hash VMAware will see.
