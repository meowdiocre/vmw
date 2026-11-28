# Timing

VMAware's `TIMER` check is the one that reports "timing anomalies". It runs a
software counter on a second vCPU, times `CPUID` against a fence instruction,
and compares the two.

The threshold is 2.75. It moves to 200 when the guest looks like a Hyper-V
host, which is the case here.

Two separate verdicts come out of that one measurement, and they need
different fixes.

| Verdict | Compares | Fires at |
|---|---|---|
| CPUID | `CPUID` leaf 0 against `lfence` | 200 |
| Exception | a real `#DB` against a software raise | 2.5 |

Both of those exit when the guest runs its own hypervisor. Each went L0 to L1
and back, so each cost several times what it should.

The leaf 0 and `#DB` handlers in
[`kvm-native-leaf0-and-db.mypatch`](../qemu/hvci-profiles.md) answer both in
L0. That took the guest to 0/83 with VBS and HVCI still on.

## Pinning

vCPU 0 to 7 sit on host CPUs `0,2,4,6,8,10,12,14`. vCPU 8 to 15 sit on
`1,3,5,7,9,11,13,15`. The host governor is `performance`. Keep both, though
neither is what fixed the check.
