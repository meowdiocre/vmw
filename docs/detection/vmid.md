# VMID

The `VMID` check reports `Microsoft Hv` as a VM vendor string unless
VMAware classifies the guest as a [Hyper-V host](hyper-v-host.md).
In that state, the same string does not trigger the check.

The diagnostic `cpuid.exe` prints leaves 0, 1, `0x40000000` to `06`,
`0x40000100`, and `0x8000000A`.
