# SVM_EXCEPTIONS

This check exercises the guest hypervisor's exception handling for AMD SVM.
In the test configuration, Hyper-V at L1 handles the exceptions and VM exits.
VMAware returns false for this check in the [Hyper-V host state](hyper-v-host.md).
