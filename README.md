<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="static/vmw-parody-dark.png">
    <img src="static/vmw-parody.png" alt="VMW logo" width="360">
  </picture>
  <p><sub><i>/viː ɛm ˈdʌbəljuː/</i></sub></p>
  <p><b>VMW</b> is just a regular pc.</p>
</div>

---

VMW makes a Windows KVM guest from one YAML profile. It builds a custom
kernel, QEMU, OVMF firmware and a libvirt domain.

The patches in `patches/` change what the guest can see: CPUID leaves, MSR
behavior, firmware tables, SMBIOS and TPM ID.

It is a test lab for [VMAware](https://github.com/kernelwernel/VMAware).
It is only tested on AMD hosts.

## Quick start

```sh
git clone --single-branch --depth=1 https://github.com/meowdiocre/vmw
cd vmw/
pip install -e .           # installs the `vmw` command

vmw status                 # check the host
vmw profile new windows-lab
vmw plan windows-lab       # show what setup will do
vmw setup windows-lab      # run setup
```

`windows-lab` is only an example name. Use your own. Look at the profile in
`configs/` before you run setup.

## Docs

Read the [docs site](https://meowdiocre.github.io/vmw/). It covers the
commands, guest tasks, lab results, and the QEMU, firmware and TPM patches.

## What you need

- `git`, Python 3.11 or newer, and `pip`.
- A Linux host with VT-x or AMD-V turned on.
- For GPU passthrough: IOMMU turned on, and a real GPU.

## Status

This is experimental and only tested on AMD hosts. `docs/roadmap.md` has the
latest guest results. They are a research log, not a checked score. When you
repeat a test, write down the host, guest, tool versions, profile and commit.

## Credits and license

Based on [AutoVirt](https://github.com/Scrut1ny/AutoVirt). Keep the upstream
credit if you change this. GPL-3.0-or-later.
