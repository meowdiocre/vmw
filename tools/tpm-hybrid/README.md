# tpm-hybrid

A split-routing TPM 2.0 proxy that sits between QEMU and swtpm.

## Wiring

libvirt gives QEMU one control socket and swtpm owns it:

```
-chardev socket,id=chrtpm,path=/run/libvirt/qemu/swtpm/12-aptwannabe-swtpm.sock
-tpmdev emulator,id=tpm-tpm0,chardev=chrtpm
```

swtpm listens on that path with `--ctrl type=unixio,path=...`.

To insert the proxy, move swtpm to a private path and point QEMU at the proxy:

```bash
# swtpm now listens somewhere QEMU never sees
swtpm socket --ctrl type=unixio,path=/run/libvirt/qemu/swtpm/aptwannabe-upstream.sock,mode=0600 \
  --tpmstate dir=/var/lib/libvirt/swtpm/<uuid>/tpm2,mode=0600,lock --tpm2

# proxy owns the socket QEMU was given
tpm-hybrid \
  --listen   /run/libvirt/qemu/swtpm/12-aptwannabe-swtpm.sock \
  --upstream /run/libvirt/qemu/swtpm/aptwannabe-upstream.sock \
  --host-tpm /dev/tpmrm0 \
  --ek-cert  /etc/tpm-hybrid/ek-cert.der
```

libvirt regenerates the swtpm command line, so in practice the proxy is started
by a `qemu` hook or a systemd unit that owns both sockets. The QEMU arguments
do not change.

## How the data channel is captured

QEMU does not connect a second socket. It creates a `socketpair`, keeps one
end, and passes the other to swtpm as `SCM_RIGHTS` on the control channel
inside `CMD_SET_DATAFD` (`tpm_emulator_prepare_data_fd` in
`backends/tpm/tpm_emulator.c`).

The proxy therefore receives that fd, creates its own `socketpair`, sends one
end to swtpm in a rewritten `CMD_SET_DATAFD`, and pumps TPM commands between
the two. Without this step there is nothing to intercept, because QEMU and
swtpm would talk directly.

## Routing

| Command | Destination |
|---|---|
| `NV_ReadPublic`, `NV_Read` on `0x01C00002`, `0x01C0000A`, `0x01C00016` | `--ek-cert`, if given |
| `CreatePrimary`, `ActivateCredential`, `MakeCredential` | `--host-tpm`, if given |
| `PCR_Extend`, `PCR_Read`, `PCR_Reset`, `PCR_Event` | swtpm |
| everything else | swtpm |

PCR operations never reach the host TPM, so guest measured boot cannot dirty
host PCR banks.

## What this cannot do

Two parts of the original design are not implementable, and the proxy does not
pretend otherwise.

**No vendor EK certificate exists on this host.** The AMD fTPM has no
certificate at `0x01C00002`, `0x01C0000A` or `0x01C00016`. All three return
`TPM_RC_HANDLE`. The EK key itself exists as the persistent handle
`0x81010001`, but AMD fTPM certificates are provisioned by the OS from AMD's
service, not stored by the firmware. `--ek-cert` can serve a certificate from
a file, but nothing on this machine can supply a genuine AMD-signed one.

**A hardware AK cannot sign a quote over guest PCRs.** `TPM2_Quote` builds
`TPMS_ATTEST` inside the TPM, including `pcrDigest` over the selected PCRs,
and signs that structure. A proxy cannot substitute a different digest without
invalidating the signature, and a verifier that checks the AK's certificate
sees the restricted-sign attributes it expects. Forwarding `Quote` to the host
TPM therefore produces a valid signature over the *host's* PCRs, not the
guest's.

## Test

```bash
cargo build --release
python3 /tmp/proxytest.py     # mock swtpm + mock QEMU, four assertions
```
