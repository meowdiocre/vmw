# SMBIOS identity

`_spoof_smbios()` in `steps/qemu.py` builds the guest's SMBIOS data from
host DMI data. The reported manufacturer depends on the host. In the
recorded test, VMAware accepted the manufacturer when it evaluated
[power capabilities](power-capabilities.md).
