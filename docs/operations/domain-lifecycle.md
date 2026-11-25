# Domain lifecycle

VMW defines the libvirt domain. Use `virsh` to manage it after deployment.
Set `VM_NAME` to the domain name on your host before running the examples.

```bash
VM_NAME=windows-lab
```

## Host services

If your setup uses host port forwards, check the one that failed before
changing the guest. The following are example ports:

| Guest service | Port |
|---|---|
| WinRM over HTTP | `5985` |
| Screen relay | `8080` |
| Desktop MCP gateway | `8766` |
| Remote Desktop | `3389` |

If WinRM hangs after a reboot, check whether the host can reach the
guest's WinRM port. If the service is running but the forward is stale,
restart the systemd unit for your forward. Replace the example unit name:

```bash
sudo systemctl restart windows-winrm.service
```

## Startup and shutdown

If a Windows guest with nested Hyper-V hangs during boot, check the
[host clock settings](../kernel/tsc.md) for TSC instability.

If `virsh start` reports `Cannot access storage file` for a removed ISO,
list the domain's block devices to find the CD-ROM target.
Replace `sdb` with that target in the eject command:

```bash
sudo virsh domblklist --inactive "$VM_NAME"
sudo virsh change-media "$VM_NAME" sdb --eject --config
sudo virsh start "$VM_NAME"
```

Shut down Windows before you reboot the host. To request a shutdown
over [WinRM](guest-access.md#winrm), run `shutdown /s /t 0`.

## Domain checks

Check the domain state and the saved CPU, feature, TPM, and Hyper-V settings:

```bash
sudo virsh domstate "$VM_NAME"
sudo virsh dumpxml --inactive "$VM_NAME" | grep -E '<cpu|<feature|<tpm|<hyperv'
```
