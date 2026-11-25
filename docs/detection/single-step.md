# SINGLE_STEP

This check exercises the guest hypervisor's handling of single-step
exceptions. In the test configuration, Hyper-V at L1 handles them.
VMAware returns false for this check in the [Hyper-V host state](hyper-v-host.md).
