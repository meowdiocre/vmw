# File transfer

Send large binaries into the guest over [WinRM](guest-access.md#winrm) as base64. Use `[IO.File]::AppendAllText` to append 6000 characters at a time. Then send a small `.ps1` that decodes the file with `[Convert]::FromBase64String`.

Avoid `certutil` and nested quotes in a single WinRM command. `cmd` and PowerShell handle quotes differently.

Build small Windows test binaries on the host with MinGW (`x86_64-w64-mingw32-gcc -O2 -s -static-libgcc`).
