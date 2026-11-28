# HYPERVISOR_BIT

`CPUID.1:ECX[31]` tells software whether a hypervisor is present.
The test configuration clears that bit in the `host-passthrough` CPU
section of the domain XML:

```xml
<cpu>
  <feature policy="disable" name="hypervisor"/>
</cpu>
```

When the KVM (L0) bit is clear at boot, Hyper-V (L1) reports guest
level 0 in CPUID leaf `0x40000006` (EAX bits 10 to 13). The value changes
from `0x0812040E` to `0x0812000E`. `is_hyperv_nested()` returns false,
so VMAware can reach its [Hyper-V host classification](../detection/hyper-v-host.md).
VMAware skips `HYPERVISOR_BIT` in that state.

Hyper-V reports itself as a root partition and still sees its own
hypervisor bit. VBS and HVCI stay on. `Win32_DeviceGuard` reports
`VBS=2` and services running `2` in the recorded test.

This is a domain XML setting. It is not a profile default.
