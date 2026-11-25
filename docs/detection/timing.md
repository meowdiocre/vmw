# Timing

VMAware's 2.8.2 `SYSTEM_TIMERS` and `TIMING` checks are clean on the
guest. Current-main `VM::TIMER` ("timing anomalies") uses a different
method: a cache-based software clock running on a second vCPU measures a
serialized instruction or `CPUID` and compares the `CPUID` latency with a
reference instruction. Under the [Hyper-V host state](hyper-v-host.md) the
ratio threshold is 200. The check's own comment notes that non-1:1 vCPU
pinning inflates the ratio.

## Measured state

- vCPUs are pinned 1:1 to distinct physical cores: vCPU 0-7 to host
  `0,2,4,6,8,10,12,14` and vCPU 8-15 to `1,3,5,7,9,11,13,15`. The
  original `<vcpupin>` mapped vCPU pairs onto SMT sibling pairs.
- The host's `scaling_governor` is `performance`.
- With both applied the check still reports DETECTED. The remaining
  difference is the nested VBS path: every guest `CPUID` is emulated by
  the L1 Hyper-V, so its latency includes the L1's #VMEXIT and emulation
  cost. Pinning and frequency scaling do not remove that cost.

Current total: `1/83`, conclusion "Running on bare metal".
