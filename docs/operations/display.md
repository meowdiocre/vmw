# Display

To apply a preferred display mode at sign-in, run a PowerShell script
from a logon task. Compare the current mode with the desired mode,
such as 1920×1080 at 60 Hz. If they differ, use `ChangeDisplaySettingsEx`
with `CDS_UPDATEREGISTRY` to save the new mode.

PowerShell 5.1 needs two special cases:

- Use `[System.Management.Automation.Language.NullString]::Value` for the device name. PowerShell converts a plain `$null` to an empty string, so `EnumDisplaySettings` returns 0.
- Get the size from an instance: `[System.Runtime.InteropServices.Marshal]::SizeOf((New-Object DEVMODE))`. PowerShell 5.1 throws an error if you use the type literal.

If the VM has both an emulated adapter and a passed-through GPU, check
which adapter drives the desktop in the interactive session.

Use [agent-desktop MCP](guest-access.md#agent-desktop-mcp) to check the display mode and bounds in the interactive session.
