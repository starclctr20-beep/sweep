# Privacy

Sweep is local-first. It does not collect, transmit, or sell personal data.

## Data processed on device

- File names, paths, sizes, modification times, bundle identifiers
- App display names and bundle metadata
- Cleanup/uninstall history (paths, sizes, timestamps, journal id)
- Settings (preferences, exclusions, retention)

Stored under `~/Library/Application Support/Sweep/`; diagnostics in `~/Library/Logs/Sweep.log`.

## Data not collected

- File contents or documents
- Screenshots, keystrokes, clipboard, browsing history
- Account identifiers, device identifiers, analytics events
- Crash reports (no crash reporter is bundled)

## Network

The only outbound request is the manual update check:

```
GET https://api.github.com/repos/starclctr20-beep/sweep/releases/latest
```

It sends no identifiers beyond a standard HTTP user agent. No download or execution occurs automatically.

## Permissions

- **Full Disk Access** is optional and used only to size and clean other apps' containers and Mail data.
- **Administrator authorization** is requested only when a `root`-owned app bundle must be moved to the Trash.

## Retention and deletion

- Cleanup journals are kept for 30 days (configurable) and can be exported or cleared in Settings.
- Uninstalling Sweep removes its Application Support directory; Trash contents follow normal macOS behavior.

## Contact

Open an issue with the `privacy` label, or use GitHub Security Advisories for sensitive reports.
