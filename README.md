<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="static/vmw-parody-dark.png">
    <img src="static/vmw-parody.png" alt="VMW logo" width="360">
  </picture>
  <p><sub><i>/viː ɛm ˈdʌbəljuː/</i></sub></p>
  <p><b>VMW</b> is just a regular pc.</p>
</div>

---

## Current state

Automates the build and management of a KVM guest running Windows, fully configured for Hyper-V, HVCI, nested virtualization, GPU passthrough, or performance-optimized bare-metal CPUID passthrough.

*Currently tested exclusively on AMD CPU architectures.*

**VMW** turns one YAML profile into a full virtualization stack: a custom kernel, a custom QEMU, custom OVMF firmware, and a libvirt domain definition. Each layer has a patch set under `patches/`. The patches change the values that guest software can read: CPUID leaves, MSR behavior, firmware tables, SMBIOS strings, and TPM identity.

The research target is [VMAware](https://github.com/kernelwernel/VMAware), an open-source VM-detection library, alongside kernel-mode checks.

## Quick start

```sh
git clone --single-branch --depth=1 https://github.com/meowdiocre/vmw
cd vmw/
pip install -e .           # installs the `vmw` command

vmw                        # same as `vmw --help`
vmw status                 # check the host before setup
vmw profile new windows-lab
```

`windows-lab` is an example name. If you already have a profile, use its
name instead. Review the profile under `configs/` before you run setup.

```sh
vmw profile validate windows-lab
vmw plan windows-lab        # preview the setup actions
vmw setup windows-lab       # run the setup
```

## Documentation

The [documentation site](https://meowdiocre.github.io/vmw/) covers
[CLI usage](docs/usage/index.md), [guest operations](docs/operations/index.md), and
the [latest lab results](docs/roadmap.md). It also explains what the
[QEMU](docs/qemu/index.md), [firmware](docs/firmware/index.md), and
[TPM](docs/tpm/index.md) changes do.

The [CI workflow](.github/workflows/ci.yml) builds the docs on pull requests.
It publishes the site to GitHub Pages only after a successful docs build from
a push to `main`.

## Prerequisites

- `git`, Python 3.11 or later, and `pip`. The install command above
  installs the Python dependencies.
- A supported Linux distribution.
- CPU virtualization (VT-x or AMD-V) enabled in the host firmware.
- For GPU passthrough, enable IOMMU (VT-d or AMD-Vi). A discrete GPU is
  recommended.

## Status

Experimental; the documented test scope is AMD hosts. The [roadmap](docs/roadmap.md) records the latest in-guest results as a research log, not a verified current detection score. Record the host, guest, tool versions, profile, and source revision when reproducing results.

## Credits

Based on [AutoVirt](https://github.com/Scrut1ny/AutoVirt). This repository packages a Python workspace and configuration workflow with kernel, QEMU, and firmware patch sets; the [documentation](docs/index.md) explains the local design. Preserve upstream attribution when adapting it.

## License

GPL-3.0-or-later.
