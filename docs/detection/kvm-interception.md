# KVM_INTERCEPTION

`KVM_INTERCEPTION` runs `VMCALL` and `VMMCALL` in user mode. 2.8.2 flags
any access violation from either instruction. Current main refines this:
a fault only counts when it is a **write** fault whose address lies inside
the 3-byte instruction, i.e. the KVM
`KVM_X86_QUIRK_FIX_HYPERCALL_INSN` instruction rewrite.

## What the guest reports

`hvprobe.exe` runs both instructions from a read-only, executable page
with a vectored exception handler:

- `VMCALL`: `0xC0000005` with `ExceptionInformation = {0 (read),
  0xFFFFFFFFFFFFFFFF}`. The fault address is a sentinel, not a real
  address: the exception comes from the Windows kernel's user-hypercall
  emulation inside the VBS root partition, not from a KVM instruction
  rewrite.
- `VMMCALL`: `0xC000001D` (`#UD`).

2.8.2 treats the synthetic access violation as the KVM rewrite and
reports "KVM attempting to patch instructions on the fly". Current main
sees `access_type == 0` and `fault_addr == -1`, so neither the write-fault
nor the in-instruction address condition holds.

## Kernel patch

The CPU architecture requires a user-mode `VMCALL` or `VMMCALL` to raise
`#UD`. `patches/Kernel/kvm-hypercall-stealth.mypatch` changes both paths:

1. `kvm_emulate_hypercall()` raises `#UD` for CPL != 0.
2. `emulator_fix_hypercall()` disables
   `KVM_X86_QUIRK_FIX_HYPERCALL_INSN` (`if (true)`), so a wrong-vendor
   instruction raises `#UD` without a rewrite.

In this nested setup the L1 Hyper-V handles the user hypercalls first, so
the L0 patch does not change the guest-visible exception.

## Installed module

The running `7.0.14-277-tkg-eevdf` module contains both changes. Earlier
checks misread `__fentry__` as the `get_cpl` call and `kvm_rip_read()`'s
register-availability bit as the quirk test. Relocation-aware
disassembly shows `kvm_emulate_hypercall` calling
`__SCT__kvm_x86_get_cpl` and `emulator_fix_hypercall` without the
instruction-patch helper. The 2026-11-25 clean rebuild produced an
equivalent module, so no reboot is required for the patch itself.

## Verified result

Current-main CI build (`vmaware_372`, run 45031915216) in the interactive
session:

```
[NOT DETECTED] Checking KVM interception...
VM detections: 1/83
```

VBS and HVCI stay on (`VBS=2`, `SecurityServicesRunning=2`). No VBS/HVCI
change is involved. The timing check was the last one left, and it's clean
now. See [Timing](timing.md).
