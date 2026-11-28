#!/usr/bin/env python3
"""Integration test for tpm-hybrid.

Mock swtpm control+data server, mock QEMU client, and assertions on the
routing decisions. No QEMU and no real swtpm involved.
"""
import array
import os
import socket
import struct
import subprocess
import sys
import tempfile
import threading
import time

HERE = os.path.dirname(os.path.abspath(__file__))
PROXY = os.path.join(HERE, "..", "target", "release", "tpm-hybrid")
CMD_SET_DATAFD = 0x10


def recv_fd(sock, n):
    msg, anc, _flags, _addr = sock.recvmsg(n, socket.CMSG_SPACE(4))
    fd = None
    for level, typ, data in anc:
        if level == socket.SOL_SOCKET and typ == socket.SCM_RIGHTS:
            fd = array.array("i", data[:4])[0]
    return msg, fd


def send_fd(sock, data, fd):
    sock.sendmsg([data], [(socket.SOL_SOCKET, socket.SCM_RIGHTS, array.array("i", [fd]))])


def tpm_cmd(code, payload=b""):
    body = struct.pack(">HII", 0x8001, 0, code) + payload
    body = body[:2] + struct.pack(">I", len(body)) + body[6:]
    return body


class MockSwtpm(threading.Thread):
    def __init__(self, path):
        super().__init__(daemon=True)
        self.path = path
        self.data = None
        self.srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.srv.bind(path)
        self.srv.listen(1)

    def run(self):
        conn, _ = self.srv.accept()
        self.ctrl = conn
        while True:
            head, fd = recv_fd(conn, 4)
            if len(head) < 4:
                return
            cmd = struct.unpack(">I", head)[0]
            if cmd == CMD_SET_DATAFD:
                self.data = socket.socket(fileno=fd)
                conn.sendall(struct.pack(">I", 0))
                threading.Thread(target=self.serve_data, daemon=True).start()
            else:
                # 4-byte canned success
                conn.sendall(struct.pack(">I", 0))

    def serve_data(self):
        while True:
            head = self.data.recv(10)
            if len(head) < 10:
                return
            size = struct.unpack(">I", head[2:6])[0]
            rest = b""
            while len(rest) < size - 10:
                chunk = self.data.recv(size - 10 - len(rest))
                if not chunk:
                    return
                rest += chunk
            code = struct.unpack(">I", head[6:10])[0]
            # echo the command code back in a valid response envelope
            resp = struct.pack(">HII", 0x8001, 14, 0) + struct.pack(">I", code)
            self.data.sendall(resp)


def main():
    tmp = tempfile.mkdtemp()
    up = os.path.join(tmp, "swtpm.sock")
    listen = os.path.join(tmp, "proxy.sock")
    cert = os.path.join(tmp, "ek.der")
    cert_bytes = bytes(range(256)) * 3
    open(cert, "wb").write(cert_bytes)

    mock = MockSwtpm(up)
    mock.start()
    time.sleep(0.2)

    p = subprocess.Popen(
        [PROXY, "--listen", listen, "--upstream", up, "--ek-cert", cert, "--verbose"],
        stderr=subprocess.PIPE,
    )
    time.sleep(0.4)

    qemu = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    qemu.connect(listen)

    # QEMU side of the data socketpair.
    a, b = socket.socketpair()
    send_fd(qemu, struct.pack(">I", CMD_SET_DATAFD), b.fileno())
    b.close()
    resp = qemu.recv(4)
    ok_setdatafd = struct.unpack(">I", resp)[0] == 0

    results = {}

    def roundtrip(cmd):
        a.sendall(cmd)
        head = a.recv(10)
        size = struct.unpack(">I", head[2:6])[0]
        rest = b""
        while len(rest) < size - 10:
            rest += a.recv(size - 10 - len(rest))
        return head + rest

    # 1. PCR_Read must reach swtpm and come back with the echoed code.
    r = roundtrip(tpm_cmd(0x17E, struct.pack(">III", 1, 0x000B, 0)))
    results["pcr_read_echo"] = struct.unpack(">I", r[10:14])[0] == 0x17E

    # 2. NV_ReadPublic on the EK index must be answered by the proxy.
    r = roundtrip(tpm_cmd(0x169, struct.pack(">I", 0x01C00002)))
    rc = struct.unpack(">I", r[6:10])[0]
    nlen = struct.unpack(">H", r[10:12])[0]
    name = r[12:12 + nlen]
    results["nv_readpublic_synth"] = rc == 0 and nlen == 34 and name[:2] == b"\x00\x0b"

    # 3. NV_Read must return the configured certificate bytes.
    r = roundtrip(tpm_cmd(0x14E, struct.pack(">IIHH", 0x40000001, 0x01C00002, 64, 0)))
    got = r[12:12 + 64]
    results["nv_read_synth"] = got == cert_bytes[:64]

    # 4. NV_Read on a non-EK index must go to swtpm.
    r = roundtrip(tpm_cmd(0x14E, struct.pack(">IIHH", 0x40000001, 0x01500001, 32, 0)))
    results["nv_read_other_echo"] = struct.unpack(">I", r[10:14])[0] == 0x14E

    print("SET_DATAFD relayed :", ok_setdatafd)
    for k, v in results.items():
        print(f"{k:24}: {v}")

    p.terminate()
    ok = ok_setdatafd and all(results.values())
    print("\nRESULT:", "PASS" if ok else "FAIL")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
