# Hyper-V settings

## Enlightenments

`<hyperv mode='custom'>` enables `relaxed`, `vapic`, `spinlocks` (4095),
`vpindex`, `runtime`, `synic`, `stimer`, `reset`, `frequencies`, and
`reenlightenment`. Libvirt 12.5 also recognizes `time` and `tlbflush`.
The nested features `stimer-direct`, `tlbflush-direct`, `emsr-bitmap`,
and `xmm-input` need a newer libvirt or raw QEMU arguments.

Reference: [`hyperv.rst`](https://github.com/qemu/qemu/blob/master/docs/system/i386/hyperv.rst)
