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
