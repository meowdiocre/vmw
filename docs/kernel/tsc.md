# TSC synchronization

Steven Noonan's `tsc=directsync` patches (`tsc-directsync-0…5`) write MSR
`0x10` to keep time stamp counters (TSCs) in sync when `IA32_TSC_ADJUST`
is unavailable. The series also handles the watchdog, suspend, and
unexpected TSC jumps.

The test host used these kernel arguments in its GRUB boot entry:

```
clocksource=tsc tsc=directsync tsc=nowatchdog iommu=pt
```

Without `nowatchdog`, the clocksource watchdog can mark the TSC unstable
again during boot. KVM then treats every virtual CPU's TSC as unreliable,
and the nested Hyper-V guest can hang at the logo.

See [Build and verify the kernel](build.md) for the clocksource checks.
