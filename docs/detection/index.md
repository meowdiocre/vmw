# Detection checks

The test environment runs [VMAware](https://github.com/kernelwernel/VMAware)
on Windows 11 with Hyper-V, virtualization-based security (VBS), and
memory integrity (HVCI). See the [roadmap](../roadmap.md) for recorded
results and [Running VMAware](../operations/vmaware.md) for the console test.

[Hyper-V host classification](hyper-v-host.md) explains how VMAware decides
which checks apply. Each page below describes one check or probe.

## CPU and hypervisor

- [HYPERVISOR_BIT](../qemu/hypervisor-bit.md): CPUID hypervisor bit.
- [HYPERVISOR_STR](../qemu/hypervisor-string.md): KVM signature and feature leaves.
- [VMID](vmid.md): Hyper-V vendor string.
- [INTERRUPT_SHADOW](interrupt-shadow.md): Interrupt handling.
- [SINGLE_STEP](single-step.md): Single-step exceptions.
- [SVM_EXCEPTIONS](svm-exceptions.md): AMD SVM exceptions.
- [Timing](timing.md): Software-clock CPUID latency in the Hyper-V host state.
- [KVM_INTERCEPTION](kvm-interception.md): User-mode hypercalls.

## Display and power

- [GPU_CAPABILITIES](gpu-capabilities.md): Display gamma ramp in a Windows session.
- [POWER_CAPABILITIES](../qemu/power-capabilities.md): Windows sleep and hibernation states.

## Firmware and hardware identity

- [BOOT_LOGO](../firmware/boot-logo.md): Boot logo hash.
- [MEASURED_BOOT](../firmware/measured-boot.md): Firmware volume measurements.
- [Identity strings](../firmware/identity-strings.md): Firmware vendor and ACPI identifiers.
- [Last BIOS time](../firmware/last-bios-time.md): Firmware performance data.
- [ACPI tables](../qemu/acpi-tables.md): Host identifiers in QEMU's tables.
- [FIRMWARE](firmware.md): DSDT, ACPI table, and SMBIOS signatures.
- [SMBIOS identity](../qemu/smbios.md): Manufacturer data reported to Windows.

## TPM

The [TPM overview](../tpm/index.md) separates observed results from the
modeled probes. These probes are not reports from an actual Vanguard run.

- [Vendor identity](../tpm/vendor-identity.md): Manufacturer values exposed to Windows.
- [EK certificates](../tpm/ek-certificates.md): Certificate issuer and trust chain.
- [ACPI TPM2 table](../tpm/acpi-table.md): Table identity and layout.
- [CRB registers](../tpm/crb-mmio.md): Vendor ID register probe.
