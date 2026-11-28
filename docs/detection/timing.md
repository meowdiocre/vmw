# Timing

VMAware's `TIMER` check ("timing anomalies") uses a cache-based counter on a
second vCPU. It times `CPUID` against a fence instruction and compares the
ratio with a threshold: 2.75 normally, 200 when the guest looks like a Hyper-V
host.

The check has two branches, and each needs its own fix:

| Branch | Compares | Threshold |
|---|---|---|
| CPUID | `CPUID` leaf 0 against `lfence` | 200 |
| Exception | hardware `#DB` against a software raise | 2.5 |

When the guest runs its own hypervisor, both exits go L0 to L1 and back. The
leaf 0 and `#DB` handlers in
[`kvm-native-leaf0-and-db.mypatch`](../qemu/hvci-profiles.md) answer them in
L0 instead.

## Result

`0/83`, "Running on bare metal", with VBS and HVCI on.

vCPU pinning is 1:1 (vCPU 0-7 to host `0,2,4,6,8,10,12,14`, vCPU 8-15 to
`1,3,5,7,9,11,13,15`) and the host governor is `performance`. Both stay set.
