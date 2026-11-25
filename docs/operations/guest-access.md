# Guest access

## WinRM

Set `WINRM_HOST`, `WINRM_USER`, and `WINRM_PASSWORD` for your guest.
If you forward WinRM to the local host, set `WINRM_HOST` to `127.0.0.1`.
These examples use WinRM over HTTP on port 5985.

```bash
nxc winrm "$WINRM_HOST" --port 5985 -u "$WINRM_USER" -p "$WINRM_PASSWORD" -x '<cmd>'
nxc winrm "$WINRM_HOST" --port 5985 -u "$WINRM_USER" -p "$WINRM_PASSWORD" -X '<powershell>'
```

WinRM runs in **session 0**. Use the interactive session for checks
that depend on the display, audio, or signed-in user. If WinRM hangs
after a reboot, see [Host services](domain-lifecycle.md#host-services).

Check for a signed-in user and query Windows Device Guard:

```bash
nxc winrm "$WINRM_HOST" --port 5985 -u "$WINRM_USER" -p "$WINRM_PASSWORD" -x 'quser'
nxc winrm "$WINRM_HOST" --port 5985 -u "$WINRM_USER" -p "$WINRM_PASSWORD" \
  -X 'Get-CimInstance Win32_DeviceGuard -Namespace root\Microsoft\Windows\DeviceGuard | Format-List'
```

## agent-desktop MCP

If you use agent-desktop, run its gateway in an unlocked interactive
Windows session. Point your MCP client at the SSE endpoint on your
network. Use the `X-API-Key` header if your gateway requires it.

To inspect or control the desktop:

1. Run `desktop_status` to check the adapter and its permissions.
2. Run `desktop_list_displays` to see the mode and bounds of each display.
3. Run `desktop_snapshot --app <exe> --interactive-only` to get element refs.
4. Pass the ref to `desktop_click` as JSON: `desktop_click -j '{"ref_id":"@<snapshot>:e4"}'`. The tool treats a bare `@…` argument as a file source and fails.
5. To save an image, use `GET /screenshot.png` from the relay or run `desktop_screenshot` with `--output-path` inside the guest. `desktop_screenshot` alone returns only metadata.

## Screen relay

Replace `RELAY_URL` with the base URL of your relay. Set `RELAY_TOKEN`
to its current access token. If you forward the relay to a local port,
use that address for `RELAY_URL`.

Save a screenshot without a browser:

```bash
curl -H "Authorization: Bearer $RELAY_TOKEN" "${RELAY_URL%/}/screenshot.png" -o screenshot.png
```

If the relay returns `401` after a restart, get its current token.
