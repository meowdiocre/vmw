# Attestation

How the vTPM is endorsed, what Windows checks, and where that stops.

## EK resolution

`swtpm-dtc` tries the TPM first and falls back to Windows.

| Source | API or path | Keys |
|---|---|---|
| NV-RAM | `Tbsi_Context_Create`, then TPM2_NV_ReadPublic and TPM2_NV_Read over `Tbsip_Submit_Command` | `0x01C00002` RSA, `0x01C0000A` ECC P-256, `0x01C00016` ECC P-384, `0x01C00100` to `0x01C00105` Pluton chains |
| NV scan | TPM2_GetCapability for handles `0x01C00000` to `0x01C001FF` | any other endorsement index |
| PCP store | `NCryptOpenStorageProvider(MS_PLATFORM_CRYPTO_PROVIDER)` then `NCryptGetProperty(NCRYPT_PCP_EKCERT_PROPERTY)` | returns an `HCERTSTORE` |
| PCP props | `PCP_RSA_EKNVCERT`, `PCP_ECC_EKNVCERT`, `PCP_EKNVCERT`, `PCP_INTERMEDIATE_CA_EKCERT` | |
| Registry | `HKLM\SYSTEM\CurrentControlSet\Services\TPM\WMI\Endorsement` | `EKCertStore\Certificates\<thumbprint>`, `EKCertStoreECC`, `EkPub`, `EkNoFetch` |
| System stores | `LocalMachine\ROOT`, `LocalMachine\CA` | imported into the candidate issuer set |

NV-RAM read order matters. The tool tries `TPM_RH_OWNER`,
`TPM_RH_ENDORSEMENT`, the index itself, then `TPM_RH_PLATFORM`, and uses the
first that authorises a 32 byte read. It then reads the index in 256 byte
chunks.

On this guest all three sources agree. There is one certificate, subject
`CN=aptwannabe:<uuid>`, issuer `CN=swtpm-localca`, and its public key is the
TPM's EK.

## What Windows checks

`Get-TpmEndorsementKeyInfo` returns that certificate as the manufacturer
certificate. `tpmtool` reports `Ready For Attestation: True`, and
`C:\Windows\Logs\MeasuredBoot\<n>.json` reports `HealthStatus: Attestable`
with `AttestationCertIsAvailable: True`.

None of that validates the issuer. Windows records what the TPM reports and
checks that the log is present and the TPM answers.

## Where it stops

The EK certificate carries the TPM's own EK public key, so `TPM2_MakeCredential`
and `TPM2_ActivateCredential` succeed against this swtpm. The key binding is
real, and a verifier that only runs the credential challenge is satisfied.

What fails is endorsement. A remote verifier checks the EK certificate against
a vendor root it trusts, and `swtpm-localca` is not one.

Copying a genuine vendor certificate into NV-RAM does not help either. That
certificate would no longer match the TPM's key, so the credential challenge
fails as well.

## PCR replay

Replaying the measured boot log reproduces most of the TPM's PCRs and not all
of them. Measured on the `baremetal` profile, SHA-256 bank, 46 events:

| PCR | Replay matches TPM |
|---|---|
| 0 | no |
| 1 to 7 | yes |
| 11 | yes |

PCR 0 holds the CRTM version, two `EV_EFI_PLATFORM_FIRMWARE_BLOB` measurements
of the firmware itself, a separator, and a 782 byte `EV_NO_ACTION` record. The
firmware can log PCR 0 information without extending it, so the replay cannot
be reconstructed from the log alone. That is why checks that use the log skip
PCR 0.

A chainboot changes the same places the log already records. An intermediary
bootloader adds an `EV_EFI_BOOT_SERVICES_APPLICATION` measurement to PCR 4, a
different Secure Boot authority changes the five `EV_EFI_VARIABLE_DRIVER_CONFIG`
events that make up PCR 7, and any stage that does not extend the log leaves a
PCR that no longer replays. PCR 0 is unfixable from inside the guest, and
PCRs 1 to 7 only replay if every stage measured itself honestly.

See [EK certificates](ek-certificates.md) for the local check and how to make
it pass.
