#!/usr/bin/env bash
# Report whether Vanguard's kernel driver loaded.
#
#   vgk_status.sh
#
# vgk is a BOOT_START kernel driver with ErrorControl set to IGNORE. When it
# loads, the service is RUNNING. When it refuses, the service is STOPPED and
# the loader error lands in WIN32_EXIT_CODE. Windows says nothing about the
# failure because ErrorControl is 0, so the service state is the only signal
# in the guest.
#
# This is the gate that matters. VMAware scoring 0 of 83 says nothing about
# it: this guest reaches 0 of 83 while vgk refuses on every profile.
#
# Exit status: 0 running, 1 stopped, 2 the guest could not be queried.
set -euo pipefail

GUEST=${GUEST:-192.168.122.85}
GUEST_USER=${GUEST_USER:-vmw}
GUEST_PASS=${GUEST_PASS:-aptwannabe}

query() {
    timeout 120 nxc winrm "$GUEST" --port 5985 -u "$GUEST_USER" -p "$GUEST_PASS" \
        --no-progress --http-timeout 110 -x "$1" 2>&1 || true
}

# sc prints "STATE : 1  STOPPED", so the word after the numeric state is
# what we want.
state_of() {
    printf '%s\n' "$1" | sed -n 's/.*STATE *: *[0-9][0-9]* *\([A-Z_][A-Z_]*\).*/\1/p' | head -1
}

OUT=$(query 'sc query vgk')
STATE=$(state_of "$OUT")
CODE=$(printf '%s\n' "$OUT" | sed -n 's/.*WIN32_EXIT_CODE *: *\([0-9][0-9]*\).*/\1/p' | head -1)

if [[ -z $STATE ]]; then
    echo "could not read vgk state from the guest" >&2
    exit 2
fi

if [[ $STATE == RUNNING ]]; then
    echo "vgk: RUNNING"
    exit 0
fi

echo "vgk: $STATE, win32 exit ${CODE:-unknown}"
if [[ ${CODE:-} == 31 ]]; then
    echo "the loader refused it (ERROR_GEN_FAILURE)"
fi

VSTATE=$(state_of "$(query 'sc query vgc')")
if [[ -n $VSTATE ]]; then
    echo "vgc: $VSTATE"
fi

exit 1
