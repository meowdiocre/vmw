# vmw

VMW builds a Windows virtual machine for KVM from a YAML profile. It
builds a patched Linux kernel, QEMU, and OVMF firmware. It also generates
the libvirt domain definition for the VM.

VMW uses [VMAware](https://github.com/kernelwernel/VMAware) to study how
guest software identifies a VM from CPU features, firmware tables, and TPM data.

## Quickstart

```console
$ git clone https://github.com/meowdiocre/vmw.git
$ cd vmw
$ pip install -e ".[dev]"
$ vmw status
```

Run `vmw` with no arguments to list commands. You can run the CLI over
SSH without a graphical session. See [Usage](usage/index.md) for all commands.

## Layout

| Section | What it covers |
|---|---|
| [Usage](usage/index.md) | CLI commands, profiles, and patches |
| [QEMU](qemu/index.md) | CPU features, ACPI tables, and SMBIOS data |
| [Firmware](firmware/index.md) | OVMF, the boot logo, and Secure Boot keys |
| [TPM](tpm/index.md) | TPM identity, firmware tables, and certificates |
| [Kernel](kernel/index.md) | Kernel patches, build steps, and module checks |
| [Detection checks](detection/index.md) | One page per documented check or probe |
| [Operations](operations/index.md) | Starting the VM, connecting to Windows, and manual scripts |
| [Roadmap](roadmap.md) | Recorded results and what remains to test |

## Status

The test environment uses Linux 7.0.14 TKG, QEMU 11.0.3, and a Windows 11
VM with GPU passthrough and memory integrity (HVCI).

The latest recorded console run, after the QEMU ACPI/AML patches,
reported one detection out of 83 checks: `firmware` and
`kvm_interception` were not detected, and only `timing anomalies`
remained. See [Roadmap](roadmap.md) for the test results.

## License

GPL-3.0-or-later. See [the repository](https://github.com/meowdiocre/vmw).
