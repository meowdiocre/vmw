#!/usr/bin/env bash
# Switch the guest between security profiles.
#
#   full        VBS + HVCI + Hyper-V role      Windows runs on an L1 hypervisor
#   hvci-off    VBS on, HVCI off               still an L1 hypervisor
#   baremetal   everything off                 no L1 hypervisor, CPUID passes
#                                              straight through to KVM
#   vbs-off     VBS/HVCI off, role untouched
#
# `baremetal` also needs the hypervisor stopped at the BCD, which is a guest
# command: bcdedit /set {current} hypervisorlaunchtype Off
#                              /set {current} vsmlaunchtype Off
#
# The in-guest registry write does not survive a boot: Windows 11 re-applies
# HVCI at startup and the DeviceGuard values are CI-protected while HVCI runs.
# Editing the SYSTEM hive offline is the only change that holds.
#
# usage: sudo hvci_profile.sh full|hvci-off|baremetal|vbs-off [domain]
# Requires: qemu-nbd, cryptsetup (bitlk), ntfs3, python3-hivex.
# The BitLocker volume uses a clear-key VMK, so no passphrase is needed.
set -euo pipefail

PROFILE=${1:?usage: $0 on|hvci-off|vbs-off [domain]}
DOMAIN=${2:-aptwannabe}
DISK=/var/lib/libvirt/images/APTWannabe-win11.vbs-recovery.qcow2
NBD=/dev/nbd0
MAP=b3
MNT=/mnt/n3

case "$PROFILE" in
  full)      VBS=1; HVCI=1; KG=1; NOHV=0 ;;
  hvci-off)  VBS=1; HVCI=0; KG=1; NOHV=0 ;;
  baremetal) VBS=0; HVCI=0; KG=0; NOHV=1 ;;
  vbs-off)   VBS=0; HVCI=0; KG=0; NOHV=0 ;;
  *) echo "unknown profile: $PROFILE" >&2; exit 2 ;;
esac

[[ $EUID -eq 0 ]] || { echo "must run as root" >&2; exit 1; }
[[ -f $DISK ]] || { echo "missing $DISK" >&2; exit 1; }

cleanup() {
  umount "$MNT" 2>/dev/null || true
  cryptsetup close "$MAP" 2>/dev/null || true
  qemu-nbd --disconnect "$NBD" >/dev/null 2>&1 || true
}
trap cleanup EXIT

echo "profile=$PROFILE VBS=$VBS HVCI=$HVCI domain=$DOMAIN"

# The hive must not be open by a running guest.
virsh -c qemu:///system destroy "$DOMAIN" >/dev/null 2>&1 || true
sleep 3

modprobe nbd max_part=16
qemu-nbd --connect="$NBD" "$DISK"
sleep 2
cryptsetup open --type bitlk "${NBD}p3" "$MAP" 2>&1 | grep -v WARNING || true
mkdir -p "$MNT"
mount -t ntfs3 -o rw,force "/dev/mapper/$MAP" "$MNT"

cp "$MNT/Windows/System32/config/SYSTEM" /tmp/SYSTEM.profile
chmod 644 /tmp/SYSTEM.profile

PROFILE="$PROFILE" VBS="$VBS" HVCI="$HVCI" KG="$KG" NOHV="$NOHV" /usr/bin/python3 - <<'PY'
import os, hivex
REG_DWORD = 4
vbs, hvci, kg_on = int(os.environ["VBS"]), int(os.environ["HVCI"]), int(os.environ["KG"])
nohv = int(os.environ["NOHV"])
h = hivex.Hivex('/tmp/SYSTEM.profile', write=True)
def find(n, name):
    for c in h.node_children(n):
        if h.node_name(c).lower() == name.lower():
            return c
    raise KeyError(name)
def setdword(n, name, val):
    h.node_set_value(n, {'key': name, 't': REG_DWORD, 'value': val.to_bytes(4, 'little')})
dg = find(find(find(h.root(), 'ControlSet001'), 'Control'), 'DeviceGuard')
setdword(dg, 'EnableVirtualizationBasedSecurity', vbs)
scen = find(dg, 'Scenarios')
hv = find(scen, 'HypervisorEnforcedCodeIntegrity')
setdword(hv, 'Enabled', hvci)
setdword(hv, 'Locked', 0)
# KeyGuard (LSA isolation) runs the secure kernel and keeps VBS alive on its
# own, so it has to move with the profile.
setdword(find(scen, 'KeyGuard'), 'Enabled', kg_on)

# Removing the Hyper-V role leaves its services registered and they re-arm at
# boot, so the profile disables them in the hive where the change holds.
if nohv:
    services = find(find(h.root(), 'ControlSet001'), 'Services')
    for svc in ('vmms', 'vmcompute', 'hvhost', 'hvservice'):
        try:
            setdword(find(services, svc), 'Start', 4)
            print("  service", svc, "Start=4")
        except KeyError:
            pass

h.commit('/tmp/SYSTEM.profile.out')
print("  VBS =", h.value_dword(h.node_get_value(dg, 'EnableVirtualizationBasedSecurity')))
print("  HVCI =", h.value_dword(h.node_get_value(hv, 'Enabled')))
print("  KeyGuard =", h.value_dword(h.node_get_value(find(scen, 'KeyGuard'), 'Enabled')))
PY

cp /tmp/SYSTEM.profile.out "$MNT/Windows/System32/config/SYSTEM"
# Replaying the transaction logs would restore the old values.
rm -f "$MNT/Windows/System32/config/SYSTEM.LOG1" "$MNT/Windows/System32/config/SYSTEM.LOG2"
sync
rm -f /tmp/SYSTEM.profile /tmp/SYSTEM.profile.out

cleanup
trap - EXIT

virsh -c qemu:///system start "$DOMAIN" >/dev/null
echo "started $DOMAIN; verify in the guest with Win32_DeviceGuard"
