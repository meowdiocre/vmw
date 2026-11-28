<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="static/vmw-parody-dark.png">
    <img src="static/vmw-parody.png" alt="VMW logo" width="360">
  </picture>
  <p><sub><i>/viː ɛm ˈdʌbəljuː/</i></sub></p>
  <p><b>VMW</b> is just a regular pc.</p>
</div>

---

VMW builds a Windows guest on KVM from a single YAML profile.

You get a patched kernel, patched QEMU, patched OVMF, and the libvirt
domain that ties them together. The patches change what the guest can
learn about the machine it thinks it's running on.

It's a lab for [VMAware](https://github.com/kernelwernel/VMAware) work.
AMD hosts only.

```sh
git clone --single-branch --depth=1 https://github.com/meowdiocre/vmw
cd vmw/
pip install -e .

vmw status
vmw profile new windows-lab
vmw plan windows-lab
vmw setup windows-lab
```

`windows-lab` is a placeholder. Use your own name, and read the profile in
`configs/` before you run setup.

Everything else is in the [docs](https://meowdiocre.github.io/vmw/).

Built on [AutoVirt](https://github.com/Scrut1ny/AutoVirt). GPL-3.0-or-later.
