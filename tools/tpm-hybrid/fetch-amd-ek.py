#!/usr/bin/env python3
"""Fetch the manufacturer EK certificate chain for this host's TPM.

    fetch-amd-ek.py [--out DIR]

AMD fTPM does not store an EK certificate in NV-RAM. Windows, and any
attestation stack, asks AMD for one keyed by the EK public key. The URI is

    https://ftpm.amd.com/pki/aia/<first 16 bytes of sha256, hex>

where the hash is over

    00 00 22 22 || uint32_be(exponent) || modulus

The certificate's AIA extension names the intermediate, and the
intermediate's AIA names the root, so the chain is walked here.

Result on this host: EK (empty subject, SAN tcg-at-tpmManufacturer
id:414D4400) <- CN=PRG-RN <- CN=AMDTPM. `openssl verify` returns OK against
AMDTPM as the anchor.

AMDTPM is not one of the certificates inside Microsoft's TrustedTpm.cab, so a
verifier that only trusts the CAB will not accept this chain. A verifier that
also trusts the machine ROOT store will, once AMDTPM is installed there.
"""
import argparse
import hashlib
import os
import struct
import subprocess
import sys
import urllib.request

DEV = "/dev/tpmrm0"
CC_READPUBLIC = 0x00000173
AMD_AIA = "https://ftpm.amd.com/pki/aia/"


def submit(cmd: bytes) -> bytes:
    with open(DEV, "r+b", buffering=0) as f:
        f.write(cmd)
        head = f.read(10)
        total = struct.unpack_from(">I", head, 2)[0]
        buf = bytearray(head)
        while len(buf) < total:
            buf += f.read(total - len(buf))
        return bytes(buf)


def read_public(handle: int) -> bytes:
    body = struct.pack(">HII", 0x8001, 10 + 4, CC_READPUBLIC) + struct.pack(">I", handle)
    r = submit(body)
    if struct.unpack_from(">I", r, 6)[0]:
        raise RuntimeError("ReadPublic failed")
    psz = struct.unpack_from(">H", r, 10)[0]
    return r[12:12 + psz]


def amd_uri(pub: bytes) -> str:
    o = 8
    pol = struct.unpack_from(">H", pub, o)[0]
    o += 2 + pol
    sym = struct.unpack_from(">H", pub, o)[0]
    o += 2
    if sym != 0x0010:
        o += 4
    o += 2  # scheme
    o += 2  # keyBits
    exp = struct.unpack_from(">I", pub, o)[0]
    o += 4
    msz = struct.unpack_from(">H", pub, o)[0]
    o += 2
    mod = pub[o:o + msz]
    e = exp or 0x10001
    h = hashlib.sha256(b"\x00\x00\x22\x22" + struct.pack(">I", e) + mod).hexdigest()
    return h[:32]


def fetch(url: str) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": "curl/8"})
    with urllib.request.urlopen(req, timeout=25) as r:
        return r.read()


def aia_of(der: bytes):
    out = subprocess.run(
        ["openssl", "x509", "-inform", "DER", "-noout", "-text"],
        input=der, capture_output=True,
    ).stdout.decode("utf-8", "replace")
    for line in out.splitlines():
        if "CA Issuers - URI:" in line:
            return line.split("URI:")[1].strip()
    return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--handle", type=lambda s: int(s, 0), default=0x81010001)
    ap.add_argument("--out", default=".")
    args = ap.parse_args()

    pub = read_public(args.handle)
    uri = amd_uri(pub)
    print("AMD URI:", uri)

    chain = []
    der = fetch(AMD_AIA + uri)
    chain.append(("ek.der", der))

    nxt = aia_of(der)
    while nxt and len(chain) < 4:
        print("AIA:", nxt)
        der = fetch(nxt)
        name = "inter.der" if len(chain) == 1 else f"root{len(chain)}.der"
        chain.append((name, der))
        subj = subprocess.run(["openssl", "x509", "-inform", "DER", "-noout", "-subject"],
                              input=der, capture_output=True).stdout.decode().strip()
        if "CN=AMDTPM" in subj:
            break
        nxt = aia_of(der)

    os.makedirs(args.out, exist_ok=True)
    for name, data in chain:
        p = os.path.join(args.out, name)
        open(p, "wb").write(data)
        print(f"wrote {p} ({len(data)} bytes)")

    if len(chain) >= 3:
        r = subprocess.run(
            ["openssl", "verify", "-CAfile", "/dev/stdin",
             os.path.join(args.out, "inter.der"), os.path.join(args.out, "ek.der")],
            input=subprocess.run(["openssl", "x509", "-inform", "DER",
                                  "-in", os.path.join(args.out, chain[-1][0])],
                                 capture_output=True).stdout,
            capture_output=True,
        )
        print(r.stdout.decode().strip() or r.stderr.decode().strip())
    return 0


if __name__ == "__main__":
    sys.exit(main())
