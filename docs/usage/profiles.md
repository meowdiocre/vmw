# Profiles

Each VM has a YAML profile in `configs/`. The guest security profiles (`full`,
`baremetal`) are a different thing: see [VBS and HVCI](../qemu/hvci-profiles.md).

The schema in `python/vmw/profiles/schema.py` defines which settings each
profile accepts. To create or edit a profile, run:

```console
$ vmw profile new <name>
```

The editor preserves existing YAML comments. The code in `python/vmw/genxml/`
converts the profile to libvirt XML. VMW checks the XML against the libvirt
schema before it calls `virsh define`.

## Shared defaults

`configs/_defaults.yml` provides shared settings. Settings in a VM profile
override the matching defaults. Most profiles only need a `name`,
`vm.memory_mib`, and a disk setting.

`vmw profile list` does not show `_defaults.yml` because it is not a VM
profile.

## Patches for Intel and AMD hosts

By default, leave `patches.{kernel,qemu,edk2}` empty. VMW selects the
Intel or AMD patch based on the host CPU. To use a specific patch, set
its file name from `patches/{Kernel,QEMU,EDK2}/`.
