# Firmware (EDK2 / OVMF)

OVMF is the UEFI firmware that the guest boots. `steps/edk2.py`
clones EDK2, applies the AMD or Intel patch, and builds OVMF.
The patches are `patches/EDK2/AMD-edk2-stable202605.patch` and
`patches/EDK2/Intel-edk2-stable202605.patch`.

- [Measured boot](measured-boot.md)
- [Boot logo](boot-logo.md)
- [Identity strings](identity-strings.md)
- [Secure Boot key enrollment](secure-boot.md)
- [Last BIOS time](last-bios-time.md)
- [Platform features and references](platform-features.md)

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

## Host paths

| What | Where |
|---|---|
| Writable NVRAM generated per domain | `/var/lib/libvirt/qemu/nvram` |
| Disk images | `/var/lib/libvirt/images/` |
| Built firmware | `/opt/vmw/firmware/` |
