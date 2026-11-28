# KVM paravirtual features

With `kvm-pv-enforce-cpuid=on`, `target/i386/kvm/kvm.c` calls
`kvm_vcpu_enable_cap` with `KVM_CAP_ENFORCE_PV_FEATURE_CPUID`.
KVM uses leaf `0x40000001` to decide which paravirtual (PV) features
the guest can use. If the guest accesses an MSR in `0x4b564d00` to
`0x4b564d08` for a feature that KVM did not advertise, KVM raises `#GP`.

```xml
<qemu:commandline>
  <qemu:arg value='-cpu'/>
  <qemu:arg value='host,kvm-pv-enforce-cpuid=on'/>
</qemu:commandline>
```

References:
[`kvm.c`](https://github.com/qemu/qemu/raw/refs/heads/master/target/i386/kvm/kvm.c),
[`kvm-pv.rst`](https://github.com/qemu/qemu/blob/master/docs/system/i386/kvm-pv.rst)

The kernel hides the same range regardless of the CPUID bits:
`patches/Kernel/kvm-hide-pv-msrs.mypatch` raises `#GP` for `0x4b564d00` to
`0x4b564d07`, which is what real Hyper-V does.
