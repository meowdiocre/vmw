<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="static/vmw-parody-dark.png">
    <img src="static/vmw-parody.png" alt="VMW logo" width="360">
  </picture>
  <p><sub><i>/viː ɛm ˈdʌbəljuː/</i></sub></p>
  <p><b>VMW</b> is just a regular pc.</p>
</div>

---

VMW builds a Windows KVM guest from one YAML profile: custom kernel, QEMU,
OVMF firmware and a libvirt domain. The patch sets in `patches/` change what
the guest can read — CPUID leaves, MSR behavior, firmware tables, SMBIOS and
TPM identity.

It is a research lab for [VMAware](https://github.com/kernelwernel/VMAware).
Tested on AMD hosts only.

## Quick start

```sh
git clone --single-branch --depth=1 https://github.com/meowdiocre/vmw
cd vmw/
pip install -e .           # installs the `vmw` command

vmw status                 # check the host
vmw profile new windows-lab
vmw plan windows-lab       # preview the setup
vmw setup windows-lab      # run it
```

`windows-lab` is an example name, so use your own. Check the profile in
`configs/` before you run setup.

## Docs

[docs site](https://meowdiocre.github.io/vmw/) — CLI usage, guest operations,
lab results, and what the QEMU, firmware and TPM patches change.

## Requirements

- `git`, Python 3.11+, `pip`.
- A Linux host with VT-x or AMD-V on.
- For GPU passthrough: IOMMU on, and a discrete GPU.

## Status

Experimental, AMD hosts. [`docs/roadmap.md`](docs/roadmap.md) keeps the latest
in-guest results as a research log, not a verified detection score. Record the
host, guest, tool versions, profile and revision when you reproduce a result.

## Credits and license

Based on [AutoVirt](https://github.com/Scrut1ny/AutoVirt). Keep the upstream
attribution when you adapt it. GPL-3.0-or-later.
