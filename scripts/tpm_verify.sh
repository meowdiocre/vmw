#!/usr/bin/env bash
# Run NotRequiem's swtpm-detector against the guest TPM.
#
#   tpm_verify.sh              run the detector as-is
#   tpm_verify.sh --trust-ca   install the host swtpm-localca as a guest root
#                              first, then run the detector
#
# The tool asks Windows for the endorsement key, pulls the EK certificate out
# of NV-RAM, and walks that certificate to a trust anchor. It accepts an
# anchor from either the downloaded TrustedTpm.cab or the machine ROOT store
# (cert_is_trusted_root, crypto.c), and build_candidate_issuer_store imports
# the system ROOT and CA stores into its candidate set. So the CA that signed
# the EK certificate only has to be a trusted root inside the guest.
#
# swtpm_setup signs the EK certificate with swtpm-localca, which lives on the
# host at /var/lib/swtpm-localca/issuercert.pem. --trust-ca pushes that
# certificate into LocalMachine\Root, and the chain then terminates there.
#
# Without --trust-ca the verdict is "not trusted", which is the honest result
# for a guest that has not been prepared.
#
# Exit status: 0 when the tool calls the TPM legit, 1 when it rejects it,
# 2 when the tool could not run.
set -euo pipefail

TRUST_CA=0
for a in "$@"; do
    case "$a" in
        --trust-ca) TRUST_CA=1 ;;
        -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
        *) echo "unknown option: $a" >&2; exit 2 ;;
    esac
done

GUEST=${GUEST:-192.168.122.85}
HOSTIP=${HOSTIP:-192.168.122.1}
PORT=${PORT:-8978}
GUEST_USER=${GUEST_USER:-vmw}
GUEST_PASS=${GUEST_PASS:-aptwannabe}
SWTPM_CA=${SWTPM_CA:-/var/lib/swtpm-localca/issuercert.pem}

URL=https://github.com/NotRequiem/swtpm-detector/releases/download/v5.2/swtpm-dtc.exe
SHA=f605ce925dc876e3e9aad176fc3c0347d468423b72dfb6d10b6b2e49843a810a

TMP=$(mktemp -d)
SRV=""
cleanup() { [[ -n $SRV ]] && kill "$SRV" 2>/dev/null || true; rm -rf "$TMP"; }
trap cleanup EXIT

cat > "$TMP/srv.py" <<'PY'
import http.server, os, sys
root, port = sys.argv[1], int(sys.argv[2])

class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        name = os.path.basename(self.path)
        p = os.path.join(root, name)
        if name not in ('verify.ps1', 'swtpm-dtc.exe', 'swtpm-localca.cer') or not os.path.exists(p):
            self.send_error(404)
            return
        data = open(p, 'rb').read()
        self.send_response(200)
        self.send_header('Content-Length', str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_POST(self):
        n = int(self.headers.get('Content-Length', 0) or 0)
        open(os.path.join(root, 'result.txt'), 'wb').write(self.rfile.read(n))
        self.send_response(200)
        self.end_headers()

    def log_message(self, *a):
        pass

http.server.HTTPServer(('0.0.0.0', port), H).serve_forever()
PY

echo "fetching swtpm-dtc v5.2"
curl -fsSL -o "$TMP/swtpm-dtc.exe" "$URL"
echo "$SHA  $TMP/swtpm-dtc.exe" | sha256sum -c --quiet - || {
    echo "release checksum mismatch" >&2
    exit 2
}

if [[ $TRUST_CA -eq 1 ]]; then
    if [[ -r $SWTPM_CA ]]; then
        cp "$SWTPM_CA" "$TMP/ca.pem"
    else
        sudo -n cat "$SWTPM_CA" > "$TMP/ca.pem" 2>/dev/null || {
            echo "cannot read $SWTPM_CA (run with sudo)" >&2
            exit 2
        }
    fi
    openssl x509 -in "$TMP/ca.pem" -outform DER -out "$TMP/swtpm-localca.cer"
    echo "trusting $(openssl x509 -in "$TMP/ca.pem" -noout -subject)"
fi

cat > "$TMP/verify.ps1" <<PS1
\$ErrorActionPreference = 'Continue'
\$log = 'C:\Tools\swtpm-verify.txt'
function L(\$m) { try { Add-Content -Path \$log -Value "\$m" } catch {} }
New-Item -ItemType Directory -Force -Path 'C:\Tools' | Out-Null
Set-Content -Path \$log -Value ''
trap { L ("TRAP: " + \$_.Exception.Message) }
try {
  if ($TRUST_CA -eq 1) {
    Invoke-WebRequest -Uri 'http://$HOSTIP:$PORT/swtpm-localca.cer' -OutFile 'C:\Tools\swtpm-localca.cer' -UseBasicParsing
    \$c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2('C:\Tools\swtpm-localca.cer')
    \$s = New-Object System.Security.Cryptography.X509Certificates.X509Store('Root','LocalMachine')
    \$s.Open('ReadWrite'); \$s.Add(\$c); \$s.Close()
    L ("trusted root: " + \$c.Subject)
  }
  Invoke-WebRequest -Uri 'http://$HOSTIP:$PORT/swtpm-dtc.exe' -OutFile 'C:\Tools\swtpm-dtc.exe' -UseBasicParsing
  \$p = Start-Process -FilePath 'cmd.exe' -ArgumentList '/c','C:\Tools\swtpm-dtc.exe < nul > C:\Tools\swtpm-raw.txt 2>&1' -NoNewWindow -Wait -PassThru
  L ("exit: " + \$p.ExitCode)
  Get-Content 'C:\Tools\swtpm-raw.txt' | Where-Object { \$_ -notmatch 'Press any key' } | ForEach-Object { L \$_ }
} catch {
  L ("ERR: " + \$_.Exception.Message)
}
Invoke-WebRequest -Uri 'http://$HOSTIP:$PORT/result' -Method POST -Body (Get-Content -Raw \$log) -UseBasicParsing -TimeoutSec 30 | Out-Null
PS1

python3 "$TMP/srv.py" "$TMP" "$PORT" &
SRV=$!
sleep 1

echo "running it in the guest"
timeout 180 nxc winrm "$GUEST" --port 5985 -u "$GUEST_USER" -p "$GUEST_PASS" \
    --no-progress --http-timeout 170 \
    -x "powershell -NoProfile -ExecutionPolicy Bypass -Command \"Invoke-WebRequest -Uri http://$HOSTIP:$PORT/verify.ps1 -OutFile C:\Tools\verify.ps1 -UseBasicParsing; powershell -NoProfile -ExecutionPolicy Bypass -File C:\Tools\verify.ps1\"" \
    >/dev/null 2>&1 || true

for _ in $(seq 1 20); do [[ -s $TMP/result.txt ]] && break; sleep 0.5; done
if [[ ! -s $TMP/result.txt ]]; then
    echo "no result came back from the guest" >&2
    exit 2
fi

echo
cat "$TMP/result.txt"

if grep -q 'TPM is legit' "$TMP/result.txt"; then
    exit 0
elif grep -q 'NOT trusted\|not trusted' "$TMP/result.txt"; then
    exit 1
else
    exit 2
fi
