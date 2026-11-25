# Usage

## CLI

All commands work over SSH without a graphical session.

```
vmw --help                    List commands
vmw status                    Check each build step and show the VM state
vmw plan <profile>            Show what setup would do without running it
vmw setup <profile>           Run all six build steps in order
vmw rebuild <step> <profile>   Run one step again, even if it is complete
vmw deploy <profile>          Generate the libvirt XML and define the VM
vmw profile list|validate|new  Manage YAML profiles
vmw patch-status              Check patch checksums and target versions
vmw patch-add <path> [ver]     Record the target version and update checksums
```

## Profiles and patches

- [Profiles](profiles.md): Create a profile and change its settings.
- [Patches](patches.md): Add a patch or check the existing patch set.

## Build steps

Setup runs these steps in order: virtualization, kernel, QEMU, EDK2,
VFIO, and deploy. VMW checks what is already complete so you can resume
an earlier run. Use `vmw plan <profile>` to preview the actions or
`vmw rebuild <step> <profile>` to repeat one step.

## Prerequisites

- `git`, Python 3.11 or later, and `pip`. Run `pip install -e .` to install
  the Python dependencies.
- A supported Linux distribution.
- CPU virtualization (VT-x or AMD-V) enabled in the host firmware.
- For GPU passthrough, enable IOMMU (VT-d or AMD-Vi). A discrete GPU is
  recommended.
