# VMAware

Run VMAware in the interactive Windows session. WinRM runs it in
session 0, where the [GPU capability check](../detection/gpu-capabilities.md)
can give a false positive.

To save the output, put this batch file in the same directory as
`vmaware.exe`. Save it as `run-vmaware.bat`.

```bat
@echo off
"%~dp0vmaware.exe" < nul > "%TEMP%\vmaware-results.txt" 2>&1
```

Run the batch file from Command Prompt in the signed-in Windows
session. Open `%TEMP%\vmaware-results.txt` to read the result.
