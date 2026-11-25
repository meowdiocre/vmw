# Patches

Each patch records the source version it targets. `vmw patch-status`
checks the patches against `patches/checksums.sha256` using SHA-256.

Add or update a patch:

```console
$ vmw patch-add patches/QEMU/AMD-v11.0.4.patch v11.0.4
$ vmw patch-status
```

To select a patch for a VM, see [Profiles](profiles.md#patches-for-intel-and-amd-hosts).
