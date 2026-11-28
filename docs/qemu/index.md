# QEMU

`steps/qemu.py` clones QEMU and applies the patch for the host CPU.
`patches/QEMU/AMD-v11.0.3.patch` and `patches/QEMU/Intel-v11.0.3.patch`
change what the guest reads through CPUID, ACPI, and SMBIOS.
The build also copies some ACPI and SMBIOS values from the host.

## Topics

- [Hyper-V settings](hyper-v.md): Enlightenments exposed to Windows.
- [KVM paravirtual features](kvm-pv.md): CPUID enforcement for KVM features.
- [ACPI tables](acpi-tables.md): Table values copied from the host.
- [SMBIOS identity](smbios.md): Manufacturer data copied from the host.
- [HYPERVISOR_BIT](hypervisor-bit.md): The CPUID hypervisor flag.
- [HYPERVISOR_STR](hypervisor-string.md): The standard and relocated KVM signature.
- [POWER_CAPABILITIES](power-capabilities.md): Sleep states reported by Windows.
- [VBS and HVCI profiles](hvci-profiles.md): Security profiles and how to switch them.
