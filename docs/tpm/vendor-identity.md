# TPM vendor identity

Windows reads the `libtpms` runtime identity through `TPM2_GetCapability`.
You can see it in `tpm.msc`, `Get-Tpm`, or Device Manager. The default values
identify the device as IBM's software TPM.

File:
[`VendorInfo.c`](https://github.com/stefanberger/libtpms/blob/master/src/tpm2/TPMCmd/Platform/src/VendorInfo.c)

```c
#define MANUFACTURER    "IBM"
#define VENDOR_STRING_1 "SW  "
#define VENDOR_STRING_2 " TPM"
#define FIRMWARE_V1     (0x20240125)
#define FIRMWARE_V2     (0x00120000)
```

## Build

Build with the vendor strings changed:

```bash
git clone https://github.com/stefanberger/libtpms.git && cd libtpms
# edit src/tpm2/TPMCmd/Platform/src/VendorInfo.c
autoreconf -i && ./configure && make -j"$(nproc)"
```

## Check from the guest

```powershell
Get-Tpm
(Get-WmiObject -Namespace "root\cimv2\security\microsofttpm" -Class Win32_Tpm).ManufacturerIdTxt
```

Or open `tpm.msc` and read "TPM Manufacturer Information".

Existing TPM state retains its saved identity. See
[Re-provisioning](ek-certificates.md#re-provisioning) for the BitLocker caution.
