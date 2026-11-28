<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="static/vmw-parody-dark.png">
    <img src="static/vmw-parody.png" alt="VMW logo" width="360">
  </picture>
  <p><sub><i>/viː ɛm ˈdʌbəljuː/</i></sub></p>
  <p><b>VMW</b> is just a regular pc.</p>
</div>

---

VMW makes a Windows KVM guest from one YAML profile.

Only tested on AMD hosts.

```sh
git clone --single-branch --depth=1 https://github.com/meowdiocre/vmw
cd vmw/
pip install -e .

vmw status
vmw profile new windows-lab
vmw plan windows-lab
vmw setup windows-lab
```

Everything else is in the [docs](https://meowdiocre.github.io/vmw/).

Based on [AutoVirt](https://github.com/Scrut1ny/AutoVirt). GPL-3.0-or-later.
