# Ring-0 leak audit

VMAware runs at ring 3. Everything it reports comes from CPUID, timing, and
state any user process can read.

A kernel driver sees more. MSRs are the easy tell, because the guest's view of
them is made up rather than fetched from the silicon. Vanguard's `vgk.sys` is
such a driver.

So "VMAware 0/83" says nothing about this surface. Here's what the driver can
actually read.

## Method

Two measurements, because either one alone can mislead.

**Dynamic.** AMD SVM intercepts MSRs through a permission bitmap (MSRPM) that
KVM allocates with `memset(pm, 0xff, ...)`, so everything starts intercepted,
then clears for the MSRs it wants native. Every intercepted access reaches the
`kvm_msr` tracepoint and carries the value KVM returned. Natively passed MSRs
never appear, because there is no exit.

**Static.** Whatever the guest did not touch, the source still answers: the
emulated surface is exactly the `case` labels in `svm_get_msr` (27) and
`kvm_get_msr_common` (63), because anything else falls through to
`rdmsrq_safe`/`wrmsrq_safe` and hits hardware.

## What the guest actually does

One boot, `kvm_msr` with no filter:

```
162,636 emulated MSR accesses across 79 distinct MSRs
```

The busiest are `EFER` (120,947), `TSC` (15,135), `APIC_BASE` (13,991) and
`MCG_CAP` (1,364). During `DriverEntry` itself the count is **zero**: `vgk`
reads no *intercepted* MSR before returning `0xC0000365`, so none of this is
the current refusal. It is what a driver *could* use.

Intercepted is the whole caveat. `APERF` and `MPERF` are deliberately passed
straight to hardware (`svm_disable_intercept_for_msr` in `svm.c`), so a read
of either never appears in `kvm_msr`. Neither does `RDTSC`, or `CPUID` once
`svm_native_cpuid=Y`. The trace proves absence of exits, not absence of reads.

## Leaks found

Each row is a value the guest could read that no real 5800H would produce.
"Hardware" is read from `/dev/cpu/0/msr` on the host.

| MSR | Name | Guest | Hardware | Kind |
|---|---|---|---|---|
| `0xC0010010` | SYSCFG | `0` | `0x740000` | SVME=1 on hardware, 0 in guest, while CPUID advertises SVM |
| `0xC0010015` | HWCR | `0x40000000` | `0x1c9000011` | stripped to only the bit Windows wrote |
| `0xC0010114` | VM_CR | `0` | `0x8` | differs |
| `0xC0010117` | VM_HSAVE_PA | `0` | `0x14d07f000` | zero while SVM is "enabled" |
| `0xC0011020` | LS_CFG | `0` | `0x4480000000000` | fabricated |
| `0xC0011021` | IC_CFG | `0` | `0x140` | fabricated |
| `0xC0011022` | DC_CFG | `0` | `0xc000000401500000` | fabricated |
| `0xC0011023` | TW_CFG | `0` | `0x2000000000000` | fabricated |
| `0xC0011029` | DE_CFG | `0x2` | `0x218000310208002` | fabricated |
| `0xC001102A` | BU_CFG2 | `0` | `0x38080` | fabricated |
| `0xC001102C` | EX_CFG | `0` | `0x400000000000000` | fabricated |
| `0x198` | PERF_STATUS | `0x4000000003E8` | **#GP** | KVM invents a P-state |
| `0x11E` | BBL_CR_CTL3 | `0xbe702111` | **#GP** | Intel-only MSR answers on AMD |
| `0xC001001B` | K7_CLK_CTL | `0x20000000` | **#GP** | K7-only MSR answers on Zen |
| `0x2C` | EBC_FREQUENCY_ID | `0x1000000` | **#GP** | Intel-only answers on AMD |
| `0x17` | PLATFORM_ID | `0` | **#GP** | Intel-only answers on AMD |
| `0x1E` | EBL_CR_POWERON | `0` | **#GP** | Intel-only answers on AMD |
| `0x606` `0x611` `0x639` `0x641` | RAPL | `0` | **#GP** | Intel-only answers on AMD |
| `0x1A0` | MISC_ENABLE | shadow | **#GP** | Intel-only answers on AMD |
| `0x1FC` | POWER_CTL | shadow | **#GP** | Intel-only answers on AMD |
| `0xCE` | PLATFORM_INFO | `MSR_PLATFORM_INFO_CPUID_FAULT` | **#GP** | answered behind a KVM cap that defaults on |
| `0x0` `0x1` | P5_MC_ADDR/TYPE | `0` | **#GP** | Pentium-only answers on AMD |

`ARCH_CAPABILITIES`, `PERF_CAPABILITIES` and `SMBASE` are in the same family
but were already safe: they are gated on CPUID bits (`X86_FEATURE_ARCH_CAPABILITIES`,
`X86_FEATURE_PDCM`) that this CPU does not set, or on `CONFIG_KVM_SMM`, so
the guest already took the `#GP`.

The `#GP` rows are the worse half. A fabricated value is a value that looks
wrong. An MSR that answers when the silicon would fault is proof of an
emulator, and it needs no knowledge of what the right answer is. `0x11E`
returning `0xbe702111` is the classic example and has been a KVM fingerprint
for years.

The SYSCFG row is the most self-contradictory: CPUID leaf `0x8000000A` is
passed through and advertises SVM, while `SYSCFG.SVME`, the bit that says SVM
is turned on, reads 0.

## Fix

One rule, applied in both `svm_get_msr` and `kvm_get_msr_common`:

```c
static int kvm_get_msr_hw(struct msr_data *msr_info)
{
	u64 hw;

	if (rdmsrq_safe(msr_info->index, &hw))
		return KVM_MSR_RET_UNSUPPORTED;
	msr_info->data = hw;
	return 0;
}
```

An MSR the CPU implements reads the CPU's value. One it doesn't implement
takes the `#GP` it takes on bare metal. `host_initiated` accesses (QEMU
programming the vCPU at creation) keep the old synthesized value, so the
emulator's own bookkeeping is unchanged.

## Residual, and not a bug

These must be virtualized and always will be: `TSC`, `EFER`, `APIC_BASE`,
the MTRRs, and `MCG_CAP`. Their values are *plausible*, consistent with a
real machine, and any hypervisor, Hyper-V included, shows the same. The
difference from the table above is that the table held values which are
*impossible*, and impossibility is what a detector looks for.

One inherent asymmetry remains: `RDMSR EFER` costs an exit (~1 µs) while
`RDMSR 0x8B` is native (~50 ns), so a driver can time the two against each
other. It cannot be removed without giving up per-vCPU EFER, and it proves
only "some hypervisor", not which. That is the same conclusion the driver
already reaches from `CPUID`.
