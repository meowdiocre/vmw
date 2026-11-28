# VBS and HVCI profiles

Three guest security profiles are supported. `scripts/hvci_profile.sh`
switches the registry side; the Hyper-V role is a separate guest step.

| Profile | VBS | HVCI | KeyGuard | Hyper-V role |
|---|---|---|---|---|
| `on` | 1 | 1 | 1 | as installed |
| `hvci-off` | 1 | 0 | 1 | as installed |
| `baremetal` | 1 | 1 | 1 | **removed** |

```bash
sudo scripts/hvci_profile.sh on        # memory integrity on
sudo scripts/hvci_profile.sh hvci-off  # VBS runs, HVCI does not
```

The script stops the domain, edits the `SYSTEM` hive offline, and restarts
it. It does not touch the BCD and needs no host-side change.

The `baremetal` profile is `on` plus removing the Hyper-V platform from the
guest. VBS does not need that role: the hypervisor is part of the OS and
starts from `hypervisorlaunchtype`, so memory integrity keeps working while
Windows no longer reports Hyper-V as installed.

```powershell
Disable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-All -NoRestart
Disable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-Tools-All -NoRestart
# the role leaves its services registered; they must be stopped as well
foreach ($s in 'vmms','vmcompute','hvhost','hvservice') {
    Stop-Service $s -Force -ErrorAction SilentlyContinue
    Set-Service  $s -StartupType Disabled -ErrorAction SilentlyContinue
}
# reboot
```

## Why the change must be offline

Writing the same values from inside the guest does not survive a boot:

```powershell
# appears to work, is reverted at startup
reg add "HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity" /v Enabled /t REG_DWORD /d 0 /f
```

Measured: `Enabled` read back as `0` immediately, and `1` after the next
boot, with `WasEnabledOnce` gone. Windows 11 re-applies the HVCI state at
startup and the `DeviceGuard` values are CI-protected while HVCI runs.
Editing the hive while the guest is off is the change that holds.

Two `reg.exe` traps in this path: it does not accept PowerShell provider
paths (`HKLM:\…`), and `New-Item -Path … -Force` on an existing key
**recreates it empty**, deleting `Enabled`/`Locked`. Write the values
explicitly with `reg.exe add` instead.

## Measured results

Guest: Win11 26200, 16 vCPU, host 5800H (Zen3), Vanguard 1.19.3-24.
VMAware is run in the interactive session, never over WinRM.

| Profile | VBS status | Services running | VMAware | `vgk` load |
|---|---|---|---|---|
| `on` | 2 | 2 (HVCI) | 1/83, bare metal | `0xC0000365` (647) |
| `hvci-off` | 2 | 0 | 1/83, bare metal | `0xC0000365` (647) |
| `baremetal` | 2 | 2 (HVCI) | 1/83, bare metal | `0xC0000365` (647) |

**No profile changes the driver's verdict.** HVCI off, and removing the
Hyper-V platform entirely, both leave the load failing with the same
`STATUS_FAILED_DRIVER_ENTRY` from a state VMAware scores as bare metal.

The load window is ~5 s of `START_PENDING` before the service settles at
`647`. A single query inside that window reports `267009`
(`SCHED_S_TASK_RUNNING`); that is the load in progress, not a success.

## CPUID parity with the host

`vgk_arch_feature_probe`-style checks read these leaves. Guest versus host
on the same boot:

| Item | Host | Guest |
|---|---|---|
| `0x80000001:ECX` bit 10 IBS | 1 | 0 |
| `0x80000001:ECX` bits 24/26/28/29 | 1 | 0 |
| `1:ECX` MONITOR | 1 | 0 |
| `0x80000007:EDX` | `0x6799` | `0x0100` |
| `0x8000000A` SVM | `0x1` | 0 |
| `6:EAX` | `0x4` | 0 |
| `0x80000022` (LBR virtualization) | 0 | 0 |

Every delta is a feature the guest's own hypervisor takes ownership of
(PMU sampling, MONITOR/MWAIT, P-states, SVM). That is what a real
VBS-enabled machine reports, so these are not host-side passthrough
defects: `host-passthrough` plus `<pmu state='on'/>` already forwards
everything the host has, and the host itself does not expose
`0x80000022`.

## The VBS caveat

Setting `EnableVirtualizationBasedSecurity=0` alone does **not** stop VBS.
Measured with that value and `KeyGuard\Enabled=0` both on disk: the guest
still reports `VBS_STATUS=2`, `HypervisorPresent=True`, and `LsaIso` still
runs. `KeyGuard` (LSA isolation) starts the secure kernel on its own, and
the BCD `vsmlaunchtype` is `Auto`, so VSM launches regardless.

Stopping VBS therefore needs a BCD change (`vsmlaunchtype off`), which is
the same class of edit that previously left this guest unbootable when
combined with `hypervisorlaunchtype off`. Do not attempt it without the
disk snapshot and the offline hive path ready.

## Zen 3

Two independent reports put the driver's success on newer cores: one user
reports Zen 3 failing with HVCI on or off and suspects Zen 4+, and another
reports the full VBS/HVCI enabled-to-disabled switch working on Zen 5 with
no host-side KVM change. This guest is a 5800H (Zen 3), and every profile
here fails identically, from a bare-metal VMAware verdict, with the
refusal originating in `DriverEntry` rather than the loader. The evidence
points to a core-generation-dependent check rather than a configuration
the host can supply.
