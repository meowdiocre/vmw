#!/usr/bin/env bash
# Switch the guest between the two security profiles.
#
#   full        VBS + HVCI + Hyper-V role      Windows runs on an L1 hypervisor
#   baremetal   everything off                 no L1 hypervisor, CPUID passes
#                                              straight through to KVM
#
# Both reach 0/83 on VMAware with the patched KVM. Getting there needed two
# independent fixes, because a guest that runs its own hypervisor pays an
# L0->L1->L0 round trip for two different exits:
#
#   - CPUID, which blew VMAware's cpuid/fence latency ratio past its 200
#     threshold, and
#   - #DB, which tripped the separate exception-ratio check
#     (best_db / best_api >= 2.5).
#
# patches/Kernel/kvm-native-leaf0-and-db.mypatch answers both in L0. Fixing
# only the first leaves the score at 1/83.
#
# The hypervisor is gated by BOTH the BCD (element 25000020) and the SYSTEM
# hive (EnableVirtualizationBasedSecurity). 25000020 = 0 alone is not enough:
# a guest with VBS still enabled in the hive launches the hypervisor and spins
# in VTL switching with no network. This script owns both.
#
# The profile and the CPUID mode are two halves of one story and are kept in
# step here:
#
#   full       -> svm_native_cpuid=N  the guest is emulated, so it presents
#                 itself as a Hyper-V root partition: VBS + HVCI on, HVBIT
#                 set, and CPUID differences are explained by its hypervisor.
#   baremetal  -> svm_native_cpuid=Y  no hypervisor in the guest at all: VBS
#                 and HVCI off and every CPUID leaf is the hardware's.
#
# Mixing them is the failure mode worth avoiding: native CPUID with VBS on
# leaves the guest's Hyper-V unable to see CPUID, and intercepted CPUID with
# VBS off advertises a hypervisor bit with nothing to justify it.
#
# `baremetal` also needs the hypervisor stopped at the BCD, which is a guest
# command: bcdedit /set {current} hypervisorlaunchtype Off
#                              /set {current} vsmlaunchtype Off
#
# The in-guest registry write does not survive a boot: Windows 11 re-applies
# HVCI at startup and the DeviceGuard values are CI-protected while HVCI runs.
# Editing the SYSTEM hive offline is the only change that holds.
#
# usage: sudo hvci_profile.sh full|baremetal [domain]
# Requires: qemu-nbd, cryptsetup (bitlk), ntfs3, python3-hivex.
# The BitLocker volume uses a clear-key VMK, so no passphrase is needed.
set -euo pipefail

PROFILE=${1:?usage: $0 full|baremetal [domain]}
DOMAIN=${2:-aptwannabe}
CPUID_PARAM=/sys/module/kvm_amd/parameters/svm_native_cpuid

DISK=/var/lib/libvirt/images/APTWannabe-win11.vbs-recovery.qcow2
NBD=/dev/nbd0
MAP=b3
MNT=/mnt/n3

case "$PROFILE" in
  full)      VBS=1; HVCI=1; KG=1; NOHV=0; BCD_HV=1 ;;
  baremetal) VBS=0; HVCI=0; KG=0; NOHV=1; BCD_HV=0 ;;
  *) echo "unknown profile: $PROFILE" >&2; exit 2 ;;
esac

[[ $EUID -eq 0 ]] || { echo "must run as root" >&2; exit 1; }
[[ -f $DISK ]] || { echo "missing $DISK" >&2; exit 1; }

cleanup() {
  umount /mnt/esp 2>/dev/null || true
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

# Neither the BCD element nor the hive is enough. Measured 2026-11-29: with
# hypervisorlaunchtype=0 on every entry and VBS=0, HVCI=0, KeyGuard=0 in the
# live control set, the guest still executed VMRUN, because the loader picks
# hvix64.exe up regardless. Renaming the two binaries is the only gate that
# holds, and it is why a baremetal boot has to be prepared offline.
for f in hvix64 hvax64; do
  if [[ $NOHV -eq 1 ]]; then
    [[ -f "$MNT/Windows/System32/$f.exe" ]] &&
      mv "$MNT/Windows/System32/$f.exe" "$MNT/Windows/System32/$f.exe.off"
  else
    [[ -f "$MNT/Windows/System32/$f.exe.off" ]] &&
      mv "$MNT/Windows/System32/$f.exe.off" "$MNT/Windows/System32/$f.exe"
  fi
done
echo "  hypervisor binaries: $(ls "$MNT/Windows/System32"/hv*64.exe* 2>/dev/null | xargs -r -n1 basename | tr '\n' ' ')"

# The hypervisor is gated by the BCD as well as the hive. Element 25000020 is
# hypervisorlaunchtype (0 = Off, 1 = Auto) and lives on the ESP, not on the
# Windows volume.
if [[ -n ${BCD_HV:-} ]]; then
  mkdir -p /mnt/esp
  mount -o rw "${NBD}p1" /mnt/esp
  cp /mnt/esp/EFI/Microsoft/Boot/BCD "/tmp/BCD.bak.$$" 2>/dev/null || true
  BCD_HV="$BCD_HV" /usr/bin/python3 - <<'PY'
import os, hivex
want = int(os.environ["BCD_HV"]).to_bytes(8, "little")
path = '/mnt/esp/EFI/Microsoft/Boot/BCD'
h = hivex.Hivex(path, write=True)
REG_BINARY = 3
hits = [0]
def walk(node):
    for c in h.node_children(node):
        if h.node_name(c) == 'Elements':
            kids = {h.node_name(x): x for x in h.node_children(c)}
            if '25000020' in kids:
                h.node_set_value(kids['25000020'],
                                 {'key': 'Element', 't': REG_BINARY, 'value': want})
                hits[0] += 1
        walk(c)
walk(h.root())
h.commit(path)
print("  hypervisorlaunchtype =", os.environ["BCD_HV"], "on", hits[0], "entries")
PY
  umount /mnt/esp
fi

cleanup
trap - EXIT

# Keep the CPUID mode in step with the profile.
case "$PROFILE" in
  full)      WANT_CPUID=N ;;
  baremetal) WANT_CPUID=Y ;;
esac
if [[ -w $CPUID_PARAM ]]; then
  echo "$WANT_CPUID" > "$CPUID_PARAM"
  echo "svm_native_cpuid=$(cat "$CPUID_PARAM") (intercept $([[ $WANT_CPUID == N ]] && echo set || echo clear))"
else
  echo "warning: kvm_amd not loaded, set svm_native_cpuid=$WANT_CPUID before starting" >&2
fi

virsh -c qemu:///system start "$DOMAIN" >/dev/null
echo "started $DOMAIN; verify in the guest with Win32_DeviceGuard"
