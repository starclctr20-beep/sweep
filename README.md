# Sweep

A native macOS cleanup and uninstall utility. Local-only, no telemetry, no account.

> Status: public preview. Distributed ad-hoc signed; notarization is not enabled yet.

## Features

- **Smart clean** — categorized scan of caches, developer artifacts, installers, browser caches, logs and mail attachments. Every deletion is moved to the Trash first.
- **Uninstall** — detects running processes and helper daemons, quits them, moves the app bundle and its leftovers to the Trash, and records an undo journal.
- **Leftover scan** — finds files left behind by apps removed outside Sweep (Containers, Group Containers, Preferences, LaunchAgents, Logs, Saved State, WebKit, Cookies).
- **Space analysis** — folder treemap based on real `du` sizes; drill down from a folder to its children.
- **Large files** — threshold filter (100 MB / 500 MB / 1 GB), automatic type classification by extension, multi-select and bulk move to Trash.
- **Settings** — auto-scan, confirmation policy, exclusions, history retention, update check.

## Architecture

```
Sweep.app
├─ Swift shell (AppKit)          window, WKWebView, Menu, update check
├─ Engine (Swift)                scanning, sizing, trash, journal, settings
└─ UI (HTML/CSS/JS)              shipped in Contents/Resources/ui
        ↕ window.sweep bridge (JSON)
```

- No third-party runtime dependencies; only AppKit / WebKit / Foundation.
- Sizes are measured with `du -sk` in batches; file contents are never read.
- Names are resolved from the bundle (`CFBundleDisplayName`), a persisted
  `Bundle ID → name` map, and a readable Bundle-ID fallback.

## Build

Requirements: macOS 13+, Xcode Command Line Tools.

```bash
cd native
./build.sh          # build/Sweep.app
./build.sh --dmg    # dist/Sweep-<version>.dmg
```

The build produces a universal binary (arm64 + x86_64). Signing uses
`CODESIGN_IDENTITY` when provided; otherwise an ad-hoc signature is applied.

## Privacy

- Scans run on-device; nothing is uploaded.
- Only file sizes and metadata are read; file contents are not inspected.
- Cleanup history stays in `~/Library/Application Support/Sweep`.
- No analytics or crash reporting.

## Known limitations

- The app is not notarized; first launch requires right-click → Open.
- Some protected locations (Mail data, other apps' containers) require Full Disk Access.
- Apps owned by `root` need an administrator prompt for removal.
- A trimmed app that Sweep has never seen can only be shown by its Bundle ID.

## License

Apache-2.0. See [LICENSE](LICENSE).
