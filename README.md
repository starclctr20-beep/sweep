# Sweep

A native macOS cleaner and uninstaller. Local-only: no account, no telemetry, no cloud processing.

**Status:** public preview · ad-hoc signed · notarization not enabled yet.

---

## What it does

| Area | Behavior |
| --- | --- |
| Smart clean | Scans caches, developer artifacts, installers, browser data, logs, mail attachments. Every removal is a move to the Trash. |
| Uninstall | Drag an `.app` into the window or pick it from the list. Stops the app and bundled helpers, matches leftovers with Strict / Enhanced / Deep tiers (bundle ID, application groups, Team ID, vendor heuristics, optional Spotlight evidence), moves everything to the Trash, writes an undo journal. |
| Leftovers | Finds data left by apps removed outside Sweep: Containers, Group Containers, Preferences, LaunchAgents, Logs, Saved State, WebKit, Cookies. |
| Space | Folder treemap based on real `du` sizes, with drill-down. |
| Large files | Threshold filter, automatic type classification, type filters, multi-select, bulk Trash. |
| Settings | Scan policy, confirmation, exclusions, **protection list**, Spotlight evidence toggle, history retention, update check. |

Design references live in [docs/DESIGN.md](docs/DESIGN.md) (Chinese). Release notes follow [CHANGELOG.md](CHANGELOG.md).

## Safety model

Sweep is built around reversible operations, not privileged deletion.

1. **Trash first.** Cleanup items are moved to the user's Trash; removal is never `unlink`.
2. **Undo window.** Uninstall records a journal and keeps a 30-day undo window.
3. **Confirmation.** Deletions require an explicit confirmation that lists paths and sizes.
4. **No content reads.** Sizes and metadata only (`du`, `stat`, bundle metadata). File contents are never parsed.
5. **Protection list.** User-protected apps, Bundle IDs and folders are excluded from cleanup, uninstall candidates and uninstall actions; protected leftovers are shown but cannot be selected.
6. **System paths.** System locations and the running app are excluded; Apple system apps are hidden by default.
7. **Privilege only when required.** Apps owned by `root` (for example, some installers) require an administrator prompt; normal apps are removed as the current user.
8. **No silent escalation.** If authorization is cancelled or denied, Sweep reports the failure instead of retrying in the background.

## Permissions

- **Full Disk Access** (optional): required to size and clean other apps' containers and Mail data. Without it, those categories are skipped with a visible notice.
- **Administrator prompt** (optional): required to move `root`-owned app bundles to the Trash.

Sweep never asks for a password for routine cache cleanup.

## Privacy

- All scanning happens on-device.
- No analytics, crash reporting, or usage collection.
- The only network request is an update check: `GET https://api.github.com/repos/starclctr20-beep/sweep/releases/latest` when the user clicks **Check for Updates**.
- Local state is stored in `~/Library/Application Support/Sweep`; logs in `~/Library/Logs/Sweep.log`.

See [PRIVACY.md](PRIVACY.md) and [SECURITY.md](SECURITY.md).

## Install

1. Download `Sweep-<version>.dmg` from [Releases](https://github.com/starclctr20-beep/sweep/releases).
2. Open the DMG and drag **Sweep** into **Applications**.
3. First launch: right-click **Sweep** → **Open** (the build is ad-hoc signed and not notarized).

Requires macOS 13 or later. Universal binary (arm64 + x86_64).

## Build

```bash
cd native
./build.sh          # build/Sweep.app
./build.sh --dmg    # dist/Sweep-<version>.dmg
```

Requirements: macOS 13+, Xcode Command Line Tools. No third-party runtime dependencies. The app is a Swift/AppKit shell hosting a bundled WKWebView UI under `Contents/Resources/ui`.

## Architecture

```
Sweep.app
├─ Swift shell (AppKit)     window, WKWebView, menu, update check
├─ Engine (Swift)           scan, size, Trash, journal, settings, uninstall
└─ UI (HTML/CSS/JS)         local bundle, no remote assets
        ↕ window.sweep bridge (JSON)
```

Sizing uses batched `du -sk`; uninstall uses `FileManager.trashItem` with fallbacks; history is a JSON journal in Application Support.

## Compatibility

- macOS 13 Ventura and later (arm64 / x86_64)
- Not a Mac App Store build (it uses unrestricted filesystem APIs by design)
- Does not support sandboxed distribution

## Known limitations

- Not notarized; Gatekeeper requires right-click → Open on first launch.
- Apps protected by SIP cannot be removed.
- Apps never seen by Sweep and already deleted can only be named by Bundle ID.
- Localized in Chinese only (UI); repository documentation is English.
- No automatic background updates.

## Legal and trademarks

- Sweep is an independent project. It is **not affiliated with, endorsed by, or sponsored by Apple Inc.**
- macOS, Mac, Finder, Xcode, and related names are trademarks of Apple Inc., used only to describe compatibility.
- Third-party product names are trademarks of their respective owners.
- Rule definitions are based on public, documented filesystem conventions and are not derived from any proprietary code or leaked material.
- No code, assets, or rule tables from other cleaners are copied. Reviewed projects and what was referenced are listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md); this includes Mole, PureMac, Pearcleaner, MacOSCleaner, mac-uninstaller, MangoDisk, Czkawka, Peel, mac-cleanup-py, and cleanmac-pro.

## Contributing

Issues and pull requests are welcome. Please read [SECURITY.md](SECURITY.md) before reporting a vulnerability. For legal or trademark concerns, open an issue with the `legal` label.

## License

[Apache License 2.0](LICENSE). Distributed on an "AS IS" basis, without warranties or conditions of any kind.
