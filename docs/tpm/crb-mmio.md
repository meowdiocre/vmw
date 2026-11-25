# CRB MMIO `0xF00`

The modeled vendor ID check reads `0xFED40000 + 0xF00`. QEMU's
`tpm_crb_mmio_read()` uses `*(u32 *)((void*)&s->regs + (addr & ~3))`
without a bounds check. At offset `0xF00`, that read falls outside
the register structure.

The host's AMD firmware TPM also returns `0xFFFFFFFF` at that offset.
A check that treats all ones as "no TPM" also flags this physical TPM.
