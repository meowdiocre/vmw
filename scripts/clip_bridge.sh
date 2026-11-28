#!/usr/bin/env bash
# Bidirectional clipboard bridge between this host and the aptwannabe guest.
#
# Moonlight has no clipboard channel. Client -> guest only works as
# Ctrl+Alt+Shift+V, which types the text out as keystrokes, and guest ->
# client does not exist at all. This script moves the clipboard out of band
# over the guest's WinRM listener.
#
#   clip_bridge.sh push   host clipboard -> guest clipboard
#   clip_bridge.sh pull   guest clipboard -> host clipboard
#
# A one-shot HTTP server is started for the transfer and torn down after, so
# nothing keeps running between calls.
set -euo pipefail

MODE=${1:?usage: $0 push|pull}
GUEST=${GUEST:-192.168.122.85}
HOSTIP=${HOSTIP:-192.168.122.1}
PORT=${PORT:-8977}
GUEST_USER=${GUEST_USER:-vmw}
GUEST_PASS=${GUEST_PASS:-aptwannabe}
GUEST_TMP='C:\Users\vmw\clip.txt'

TMP=$(mktemp -d)
SRV=""
cleanup() { [[ -n $SRV ]] && kill "$SRV" 2>/dev/null || true; rm -rf "$TMP"; }
trap cleanup EXIT

cat > "$TMP/srv.py" <<'PY'
import http.server, os, sys
root, port = sys.argv[1], int(sys.argv[2])
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        p = os.path.join(root, 'clip.txt')
        data = open(p, 'rb').read() if os.path.exists(p) else b''
        self.send_response(200)
        self.send_header('Content-Length', str(len(data)))
        self.end_headers()
        self.wfile.write(data)
    def do_POST(self):
        n = int(self.headers.get('Content-Length', 0) or 0)
        open(os.path.join(root, 'clip.txt'), 'wb').write(self.rfile.read(n))
        self.send_response(200)
        self.end_headers()
    def log_message(self, *a):
        pass
http.server.HTTPServer(('0.0.0.0', port), H).serve_forever()
PY

winrm() {
    timeout 120 nxc winrm "$GUEST" --port 5985 -u "$GUEST_USER" -p "$GUEST_PASS" \
        --no-progress --http-timeout 110 -x "$1" >/dev/null 2>&1
}

python3 "$TMP/srv.py" "$TMP" "$PORT" &
SRV=$!
sleep 1

case "$MODE" in
push)
    wl-paste --no-newline > "$TMP/clip.txt"
    echo "pushing $(wc -c < "$TMP/clip.txt") bytes to the guest"
    winrm "cmd /c \"curl.exe --noproxy * -s -o $GUEST_TMP http://$HOSTIP:$PORT/ & powershell -NoProfile -c \\\"Set-Clipboard -Value (Get-Content -Raw '$GUEST_TMP')\\\"\""
    ;;
pull)
    rm -f "$TMP/clip.txt"
    echo "pulling the guest clipboard"
    winrm "cmd /c \"powershell -NoProfile -c \\\"Set-Content -Path '$GUEST_TMP' -Value (Get-Clipboard -Raw) -NoNewline -Encoding UTF8\\\" & curl.exe --noproxy * -s -X POST --data-binary @$GUEST_TMP http://$HOSTIP:$PORT/\""
    for _ in $(seq 1 20); do [[ -s $TMP/clip.txt ]] && break; sleep 0.3; done
    if [[ -f $TMP/clip.txt ]]; then
        wl-copy < "$TMP/clip.txt"
        echo "copied $(wc -c < "$TMP/clip.txt") bytes to the host clipboard"
    else
        echo "guest clipboard was empty or unreachable" >&2
        exit 1
    fi
    ;;
*)
    echo "unknown mode: $MODE" >&2
    exit 2
    ;;
esac
