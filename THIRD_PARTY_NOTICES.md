# Third-Party Notices and Provenance

Sweep is an independent implementation. It contains **no third-party source code, binaries, assets, or rule tables**. No GPL/Commons-Clause code was copied, linked, or translated.

The projects below were reviewed for public behavior, UX patterns, and filesystem coverage. Concepts were re-implemented from observable behavior and public documentation. License values are as reported upstream at review time; always verify the current upstream license.

## Projects referenced

| Project | License (upstream) | What was referenced |
| --- | --- | --- |
| [tw93/Mole](https://github.com/tw93/Mole) | GPL-3.0 | Rule-file schema (id/version/glob/risk/guard/restore), dry-run UX, allowlist and JSONL operation log concepts |
| [momenbasel/PureMac](https://github.com/momenbasel/PureMac) | MIT (per upstream docs at review time) | "10-level" leftover matching, sensitivity tiers, Team ID / entitlement evidence, evidence-based confidence, allowlist and symlink-guard concepts |
| [Freemacsoft AppCleaner](https://freemacsoft.net/appcleaner/) | Closed-source freeware (no public source license) | Drag-an-app-to-uninstall interaction, related-file review and protection concepts only; **no code, assets or rule data were used** |
| [alienator88/Pearcleaner](https://github.com/alienator88/Pearcleaner) | Apache-2.0 + Commons Clause (source-available) | Uninstall flow, Finder-extension entry, privileged-removal UX, undo concepts |
| [AlexTkDev/MacOSCleaner](https://github.com/AlexTkDev/MacOSCleaner) | Custom source-available (see upstream) | Quit → `launchd bootout` → Trash pipeline, single-prompt privileged deletion |
| [velofy/mac-uninstaller](https://github.com/velofy/mac-uninstaller) | MIT | Trash-only uninstaller baseline |
| uninstally | MIT/BSD (as reported) | Finder extension entry point; idea only |
| MangoDisk | GPL-3.0 (as reported) | "Rules as data": versioned rule files, diffable rules |
| [Czkawka](https://github.com/qarmin/czkawka) | MIT (as reported) | Duplicate/large-file discovery algorithm ideas |
| Peel | GPL-3.0 (as reported) | Explainable uninstall interaction |
| mac-cleanup-py | MIT (as reported) | Cleanup rule checklist coverage |
| [khalilbenaz/cleanmac-pro](https://github.com/khalilbenaz/cleanmac-pro) | MIT | Trash-first cleanup baseline |

## What was not used

- No source files, snippets, comments, or assets from the projects above
- No GPL/Commons-Clause code in this repository or in the distributed binary
- No proprietary or leaked Apple material
- No third-party application icons are bundled; the app displays icons provided by macOS at runtime

## Platform frameworks

AppKit, WebKit, Foundation, and Security are Apple system frameworks used under the macOS SDK license.

## Trademarks

- Apple, macOS, Mac, Finder, and Xcode are trademarks of Apple Inc., used only to describe compatibility.
- All other product names are trademarks of their respective owners. References are descriptive and do not imply endorsement or affiliation.

## Corrections

If you believe a project is missing from this list or a license is misstated, open an issue with the `legal` label; we will correct or remove the reference promptly.
