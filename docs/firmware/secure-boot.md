# Secure Boot key enrollment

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
