# Sweep native (macOS 13+)

Swift + WKWebView implementation of the Sweep design. The UI lives in `Resources/ui` (no network, no CDN); `Engine.swift` does the file-system work and talks to JS over a small JSON bridge.

## Build

```bash
cd native
./build.sh          # build/Sweep.app (universal, ad-hoc signed)
./build.sh --dmg    # dist/Sweep-1.0.0.dmg
./build/Sweep.app/Contents/MacOS/Sweep --selftest
```

Requires Xcode Command Line Tools. If the default SDK and `swiftc` versions disagree (CLT partial update), `build.sh` falls back to `MacOSX26.sdk` when present.

## What it does

- Scan nine categories (caches, dev caches, installers, Trash, browser caches, logs, mail attachments, simulator caches) and show size / file count / risk.
- Clean selected categories into the system Trash; Undo restores them for 30 days. Emptying Trash is permanent and needs a second confirmation.
- Uninstall apps from `/Applications` + `~/Applications`, find leftovers by Bundle ID / name / containers / LaunchAgents, move them to Trash together.
- Leftover scan for orphaned containers/caches/preferences.
- Space analysis (Library, Applications, Documents, Downloads, Pictures, Movies, Music, Desktop) and large files (1 GB / 500 MB / 100 MB thresholds).
- Settings: auto scan, confirm list, undo window, exclusions, big-file threshold; “Check for updates” reads the latest GitHub Release (opens the download page).

## Safety

- Only `$HOME` subtree and `/Applications` are writable targets; `/System`, `/usr`, `/Library` are refused.
- Excluded folders win over every rule; paths, symlinks and sizes are re-checked before moving.
- No file content is read; no network calls, no telemetry.

## Signing & notarization

Default builds are ad-hoc signed (no Apple account needed).

Developer ID + notarization:

```bash
export CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)"
./build.sh --dmg

# one-time: store notary credentials in the keychain
xcrun notarytool store-credentials "sweep-notary" \
  --apple-id "you@example.com" --team-id "TEAMID" --password "app-specific-password"

NOTARY_PROFILE=sweep-notary ./scripts/notarize.sh
```

`notarize.sh` zips the app, submits with `notarytool --wait`, staples the `.app`, rebuilds the dmg from the stapled app, and staples/validates the dmg. Hardened runtime is enabled and `Sweep.entitlements` only allows JIT for WebKit.

CI cannot notarize without secrets; `native.yml` builds an ad-hoc dmg today.

## Limitations

- Not notarized: first launch needs right-click → Open (or allow in Privacy & Security).
- Mail caches and some logs need Full Disk Access (the banner links to the right settings pane).
- UI copy is Chinese only; no auto-update.
