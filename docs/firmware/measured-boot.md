# MEASURED_BOOT

VMAware reads the firmware measurement log for
`EV_EFI_PLATFORM_FIRMWARE_BLOB` (event `0x80000008`, PCR 0).
`measured_boot()` in `vmaware.hpp` compares each recorded base address
and length with known OVMF values:

```c
if ((base_addr == 0x830000 && blob_len == 0xD0000) ||   /* PEIFV */
    (base_addr == 0x900000 && blob_len == 0xE80000)) {  /* DXEFV */
    return true;
}
```

Each branch requires both the base address and the length to match.
A volume at a different address no longer matches that branch.

## Fix

`patches/EDK2/AMD-edk2-stable202605.patch` changes `MEMFD_BASE_ADDRESS`
from `0x800000` to `0x820000` in
`OvmfPkg/Include/Fdf/OvmfPkgDefines.fdf.inc`.
`OvmfPkg/Include/Fdf/MemFd.fdf.inc` places PEIFV at `+0x030000` and
DXEFV at `+0x100000`. Both volumes move because their offsets stay fixed.

| PCD | Value | VMAware expects |
|---|---|---|
| `PcdOvmfPeiMemFvBase` | `0x850000` | `0x830000` (no match) |
| `PcdOvmfPeiMemFvSize` | `0x0D0000` | `0x0D0000` |
| `PcdOvmfDxeMemFvBase` | `0x920000` | `0x900000` (no match) |
| `PcdOvmfDxeMemFvSize` | `0xE80000` | `0xE80000` |

This patch changes `OVMF_CODE.fd` only. `OVMF_VARS.fd` does not depend
on `MEMFD_BASE_ADDRESS`, so the enrolled Secure Boot keys and the
domain's NVRAM stay valid.

## Rollback

To restore the previous firmware, copy the backup over `OVMF_CODE.fd`:

```bash
cp /opt/vmw/firmware/OVMF_CODE.fd.pre-memfd.bak \
   /opt/vmw/firmware/OVMF_CODE.fd
```

## Applying a firmware change

QEMU loads its firmware files when the domain starts. Shut down the
domain and start it again after replacing the firmware. A restart
from inside Windows keeps the old image.

To check which image QEMU has open, run:

```bash
ls -l /proc/<pid>/fd | grep OVMF_CODE
```

If a firmware change triggers BitLocker recovery, suspend protection
for one boot before you apply the change again:

```powershell
manage-bde -status C:
manage-bde -protectors -disable C: -RebootCount 1
```
