# Manual scripts

The scripts in `resources/scripts/` run on the Linux host or in the
Windows guest. Run them by hand unless noted here. The QEMU build calls
`resources/scripts/Linux/SMBIOS.py` from `steps/qemu.py` to create
`smbios.bin`.

## Linux (host side)

### `vbios-dumper.sh`

Saves the GPU's video BIOS to a `.rom` file. The script detaches the GPU
driver, enables reads at `/sys/bus/pci/devices/<BDF>/rom`, and copies
the ROM. It then disables ROM reads and reattaches the driver.

Run `lspci` to find your GPU's PCI address. Replace `0000:01:00.0` in
the script with that address. If a GPU needs a video BIOS to avoid
Code 43, point the passthrough profile to the saved file.

### `vbios-dumper-safe.sh`

Use this version on laptops because a driver detach or ROM read can
hang. The script sets timeouts for both steps and checks the file size.
It reattaches the driver on failure and prints the first few bytes
so you can check the dump. Use `vbios-dumper.sh` on a desktop.

### `evdev-auto.sh`

Finds keyboards and mice under `/dev/input/by-id/` and
`/dev/input/by-path/`. The script uses real paths to remove duplicates
and prints a libvirt `<input type="evdev">` block for each device.

For a single-GPU passthrough setup, paste the blocks into the domain
XML's `<devices>` section. The default `shift-shift` shortcut switches
the keyboard and mouse to the guest.

### `arch_kernel_downgrade.sh`

Installs Linux `6.10.arch1-2` and its headers from the Arch Linux
Archive. The script adds `IgnorePkg` to `pacman.conf` so `pacman -Syu`
does not upgrade the kernel. It then rebuilds the initramfs and reboots.

Use this script to roll back a kernel that breaks a build or prevents
the guest from booting. To select another release, edit the package
version at the top of the script.

## Windows (guest side)

### `EDID_OVERRIDE.ps1`

Run as Administrator in the guest. The script reads each monitor's
EDID through WMI and clears its serial number fields. It updates the
checksum and saves the result to the monitor's `EDID_OVERRIDE` registry
key. It then restarts the display drivers to apply the change.

### `qemu-cleanup.ps1`

Run in the guest after you remove or replace a VirtIO device. The script
downloads Sysinternals PSTools if needed and uses PsExec to run as
SYSTEM. It removes entries in `HKLM\SYSTEM\CurrentControlSet\Enum`
that match `VEN_1AF4`, `DEV_1B36`, or `SUBSYS_11001AF4`. It also removes
every subkey under `Enum\SCSI`.
