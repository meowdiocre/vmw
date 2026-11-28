# TPM endorsement key certificates

[swtpm](https://github.com/stefanberger/swtpm) creates the endorsement
key (EK) and platform certificates:

```bash
swtpm_setup \
  --tpmstate <dir> \
  --tpm2 \
  --create-ek-cert \
  --create-platform-cert \
  --lock-nvram
```

## EK certificate chain

`swtpm_setup --create-ek-cert` uses the local `swtpm-localca` certificate
authority. The guest's certificate has subject `CN=<guest>:<uuid>`
and issuer `CN=swtpm-localca`.

The chain does not lead to a vendor or Microsoft TPM root. A check that
requires a Microsoft TPM Root CA thumbprint rejects it.

## swtpm-detector

[NotRequiem/swtpm-detector](https://github.com/NotRequiem/swtpm-detector) is a
separate detector. It does not touch anything VMAware measures. It asks
Windows for the EK public key, reads the EK certificate out of NV-RAM, and
tries to chain that certificate to a Microsoft TPM root from
`TrustedTpm.cab`. The leaf has to carry the same public key as the TPM.

Ours fails:

```console
$ scripts/tpm_verify.sh
Certificate:
Subject: aptwannabe:2b4c9a64-0f9b-47b5-819b-6274ea8246bd
Issuer : swtpm-localca
[!] No valid issuer certificate found in CAB or through AIA.

[-] Result: TPM is NOT trusted (EK failed Microsoft PKI validation).
Version: v5.2
```

`scripts/tpm_verify.sh` pins the v5.2 release and its SHA-256, serves the
binary to the guest over a one-shot HTTP server, and prints the verdict. It
exits 0 when the TPM passes, 1 when it is rejected, and 2 when the tool could
not run. The guest needs egress, because the tool fetches `TrustedTpm.cab`
from `go.microsoft.com` itself.

No configuration changes this. The chain needs a leaf signed by a vendor root,
and we don't have those private keys. A certificate we sign ourselves fails
the chain check. A genuine vendor certificate doesn't match our EK's public
key. The tool's own README calls the check unbypassable, and it is.

Installing our own CA in the guest does nothing either. The trust anchors come
from the downloaded CAB, not from the Windows certificate store.

The attestation half of the tool never runs. It starts only after the chain
validates.

VMAware's 0 of 83 says nothing about any of this. The two scores measure
different surfaces.

## Re-provisioning

**Caution:** Do not replace the TPM state for a BitLocker-protected
guest unless you have its recovery key. Re-provisioning the vTPM breaks
the guest's BitLocker binding. Windows can require the key after a TPM reset.

`swtpm_setup` saves the TPM identity the first time it runs. To apply
new vendor values, remove the old state before you run it again:

```bash
rm -rf <dir>/*; mkdir -p <dir>

swtpm_setup \
  --tpmstate <dir> \
  --tpm2 \
  --create-ek-cert \
  --create-platform-cert \
  --lock-nvram
```
