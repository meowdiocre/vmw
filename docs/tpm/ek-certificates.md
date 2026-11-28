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
walks that certificate to a trust anchor.

`scripts/tpm_verify.sh --trust-ca` installs the host's `swtpm-localca` as a
guest root, then runs the tool. Both profiles pass:

```console
$ scripts/tpm_verify.sh --trust-ca
trusting subject=CN=swtpm-localca
trusted root: CN=swtpm-localca
Certificate:
Subject: aptwannabe:2b4c9a64-0f9b-47b5-819b-6274ea8246bd
Issuer : swtpm-localca
  Certificate:
  Subject: swtpm-localca
  Issuer : swtpm-localca-rootca

[*] Running attestation checks...
[+] Result: TPM is legit.
Version: v5.2
```

Without `--trust-ca` the same guest is rejected, because `swtpm-localca` is
not a trusted root yet.

### Why that works

`cert_is_trusted_root` in `crypto.c` accepts a certificate from the downloaded
`TrustedTpm.cab` **or** from the machine ROOT store, and
`build_candidate_issuer_store` imports the system ROOT and CA stores into its
candidate set. The anchor only has to be trusted inside the guest.

That is a hole in the check, not a property of the TPM. The guest still has no
vendor-issued EK, and the tool's README says the check cannot be bypassed.
Adding the signing CA as a root bypasses it anyway.

The attestation half does run once the chain passes, and it passes as well.
PCR 7 rebuilt from the TCG log matches the TPM's PCR 7, so the vTPM is at
least self-consistent.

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
