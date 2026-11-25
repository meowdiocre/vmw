# INTERRUPT_SHADOW

This check exercises the guest hypervisor's interrupt handling.
In the test configuration, Hyper-V at L1 handles the relevant exits.
VMAware returns false for this check in the [Hyper-V host state](hyper-v-host.md).
