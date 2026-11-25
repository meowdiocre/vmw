# Build and verify the kernel

## Build

```bash
cd src/linux-tkg
rm -rf linux-src-git
git --git-dir=linux-kernel.git worktree prune
makepkg -f --noconfirm </dev/null
```

`makepkg` prepares the source, compiles the kernel, and creates these
packages. Build time depends on the host.

```
linux70-tkg-eevdf-7.0.14-<pkgrel>-x86_64.pkg.tar.zst
linux70-tkg-eevdf-headers-7.0.14-<pkgrel>-x86_64.pkg.tar.zst
```

## Install

```bash
sudo pacman -U linux70-tkg-eevdf-7.0.14-<pkgrel>-x86_64.pkg.tar.zst \
               linux70-tkg-eevdf-headers-7.0.14-<pkgrel>-x86_64.pkg.tar.zst
sudo install -Dm644 /usr/lib/modules/7.0.14-<pkgrel>-tkg-eevdf/vmlinuz \
  /boot/vmlinuz-linux70-tkg-eevdf
sudo mkinitcpio -p linux70-tkg-eevdf
sudo grub-mkconfig -o /boot/grub/grub.cfg
```

Copy `vmlinuz` to `/boot` because the TKG package installs it only under
`/usr/lib/modules`.

## Verify after reboot

```bash
uname -r                                   # 7.0.14-<pkgrel>-tkg-eevdf
pacman -Q linux70-tkg-eevdf
cat /sys/devices/system/clocksource/clocksource0/current_clocksource   # tsc
sudo dmesg | grep -iE 'TSC warp|Marking TSC unstable'                  # empty
```

## Check the installed KVM module

Check the code in the installed module to see whether it includes both
[hypercall changes](../detection/kvm-interception.md):

```bash
zstd -d -f /usr/lib/modules/7.0.14-<pkgrel>-tkg-eevdf/kernel/arch/x86/kvm/kvm.ko.zst \
  -o /tmp/kvm.ko
objdump -d --disassemble=kvm_emulate_hypercall /tmp/kvm.ko | head
objdump -d --disassemble=emulator_fix_hypercall /tmp/kvm.ko | head
```

With the patch, `kvm_emulate_hypercall` calls `get_cpl` at entry and
branches to the exception path. `emulator_fix_hypercall` has no
instruction-patch path and no `testq $0x10000,0x1b8(%rdi)` check for
`KVM_X86_QUIRK_FIX_HYPERCALL_INSN`.

`makepkg` packages the `arch/x86/kvm/kvm.ko` from its own build tree.
If the source has a change but the installed module does not, rebuild
from a clean `linux-src-git`. Check the module code instead of relying
on versions or timestamps.
