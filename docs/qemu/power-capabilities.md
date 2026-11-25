# POWER_CAPABILITIES

VMAware's `power_capabilities()` reads `SystemPowerCapabilities` with
`NtPowerInformation`. These patterns determine the result:

| Pattern | Verdict |
|---|---|
| `(S0 \|\| S3) && (S4 \|\| HiberFilePresent)` | physical |
| `!(S0\|\|S3\|\|S4\|\|Hiber) && (S1\|\|S2)` | VM |
| nothing supported | VM |

When Windows is a Hyper-V root partition, the hypervisor controls its
power states. In the recorded test, `powercfg /a` reported that the
hypervisor blocked S3 sleep and hibernation despite the QEMU FADT flags.

Setting `LOW_POWER_S0_IDLE_CAPABLE` in the QEMU FADT did not change the
result. Windows reads that flag only at ACPI revision 5 or later.
At that revision, a mismatched sleep-register layout can stop the VM
from booting.

`PlatformAoAcOverride` sets S0. With S0 set, neither VM pattern in the
table matches. See [SMBIOS identity](smbios.md) for the manufacturer check.

```
reg add "HKLM\SYSTEM\CurrentControlSet\Control\Power" ^
  /v PlatformAoAcOverride /t REG_DWORD /d 1 /f
```

This setting changes the registry, not the hardware. A later version
of VMAware can check the same key.
