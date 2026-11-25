# HYPERVISOR_STR

This page covers the KVM vendor strings visible through CPUID. VMAware
skips `HYPERVISOR_STR` in the [Hyper-V host state](../detection/hyper-v-host.md).
The relocated KVM signature matters earlier, when VMAware chooses that state.

## Standard KVM leaves

This setting hides the standard KVM signature (`KVMKVMKVM`) and
feature bits in CPUID leaves `0x40000000` and `0x40000001`:

```xml
<features>
  <kvm>
    <hidden state="on"/>
  </kvm>
</features>
```

Reference: [`kvm_para.h`](https://gitlab.com/qemu-project/qemu/-/blob/master/include/standard-headers/asm-x86/kvm_para.h)

## Relocated KVM signature

With Hyper-V enlightenments on, QEMU moves the KVM signature to
`KVM_CPUID_SIGNATURE_NEXT` (`0x40000100`). The `cpu->expose_kvm`
branch in `target/i386/kvm/kvm.c` writes `KVMKVMKVM` there. The hidden
setting does not cover that leaf. A physical Hyper-V host reports
`Microsoft Hv` at `0x40000000` and no KVM signature at `0x40000100`.

`patches/QEMU/hide-kvm-sig-with-hyperv.patch` writes the signature only
at its original location, `KVM_CPUID_SIGNATURE`:

```c
} else if (cpu->expose_kvm && kvm_base == KVM_CPUID_SIGNATURE) {
```

## Build and install

```bash
ninja -C src/v11.0.3/build qemu-system-x86_64
sudo install -m755 src/v11.0.3/build/qemu-system-x86_64 \
  /opt/vmw/emulator/bin/qemu-system-x86_64
```

Stop and start the domain to use the new binary. The guest then reads
zeros from `0x40000100`. VMAware treats those zeros as an empty vendor
string.
