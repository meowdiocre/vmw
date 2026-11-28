# vmw

VMW builds a Windows guest on KVM from a YAML profile. A patched kernel,
patched QEMU, patched OVMF, and the libvirt domain that ties them together.

The point is [VMAware](https://github.com/kernelwernel/VMAware). It shows how
guest software works out that it's on a VM, using CPU features, firmware
tables and TPM data.

## Quickstart

```console
$ git clone https://github.com/meowdiocre/vmw.git
$ cd vmw
$ pip install -e ".[dev]"
$ vmw status
```

`vmw` on its own lists the commands. The CLI runs fine over SSH, no graphical
session needed. See [Usage](usage/index.md).

## Layout

| Section | What's in it |
|---|---|
| [Usage](usage/index.md) | Commands, profiles, patches |
| [QEMU](qemu/index.md) | CPU features, ACPI tables, SMBIOS |
| [Firmware](firmware/index.md) | OVMF, boot logo, Secure Boot keys |
| [TPM](tpm/index.md) | TPM identity, tables, certificates |
| [Kernel](kernel/index.md) | Patches, build, module checks |
| [Detection checks](detection/index.md) | One page per check |
| [Operations](operations/index.md) | Start the guest, connect, manual scripts |
| [Roadmap](roadmap.md) | Results and what's left |

## Status

Linux 7.0.14 TKG, QEMU 11.0.3, Windows 11, GPU passthrough, memory integrity
on. The latest console run reports 0 detections out of 83 with VBS and HVCI
both running. Numbers are in the [roadmap](roadmap.md).

## License

GPL-3.0-or-later. See [the repository](https://github.com/meowdiocre/vmw).
