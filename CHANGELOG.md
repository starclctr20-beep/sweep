## [1.7.0] - 2026-12-14
### Added
- **Duplicate files**: scans `~/Downloads`, `~/Documents`, `~/Desktop`, `~/Pictures`, `~/Movies`, `~/Music` for byte-identical files (size → 16 KB SHA-256 prefix → full SHA-256), keeps one copy per group by default and lets you review every path before moving the rest to the Trash.
- **Duplicate photos**: exact duplicates by the same staged hash; an optional **similar photos (beta)** pass uses dHash + aHash with aspect-ratio guard and marks every extra hit as review-only.
- Every group defaults to keeping one item (largest / earliest); deleting still goes through the Trash and the 30-day undo journal.

### Changed
- Duplicate detection runs in the background with progress events; protected apps, bundles and directories are excluded.
- `README` and `THIRD_PARTY_NOTICES` updated: duplicate heuristics were written locally, with Czkawka/fclones listed only as algorithm inspiration (no code copied).

## [1.6.0] - 2026-12-14
### Added
- Protection list for apps, Bundle IDs and folders; protected items are skipped by scan, clean and uninstall.
- Optional Spotlight evidence for Deep uninstall matching, capped at 6 review-only candidates.

# Changelog

All notable changes to Sweep are documented here. The format follows Keep a Changelog; versions follow SemVer.

## [1.5.1] - 2026-12-14
### Fixed
- Loading orb no longer jumps back to 0% and climbs again. Multiple concurrent `apps` requests were each resetting the counter; the loader now has a single in-flight guard, one animation timer, and a monotonic max, so it only goes up.

 - 2026-12-14
### Added
- Water-fill loading orb for `Reading applications`: rising liquid level, ripple surface and live percentage driven by the real app count, with a calm estimate if the bridge is slow.
- Shimmer wave on scan progress bars so long scans feel alive instead of frozen.

### Changed
- Loading no longer uses a bare spinner for the uninstall list; it shows what file is being read and why.

 - 2026-12-14
### Added
- Drag-and-drop uninstall: drop any `.app` on the window to open its review sheet.
- Uninstall matching tiers: **Strict** (identifier only), **Enhanced** (identifier + name + containers), **Deep** (application groups, Team ID containers and vendor heuristics; extra hits marked **needs confirmation** and unchecked by default).
- Entitlement-derived application group discovery via `codesign` (e.g. `UBF8T346G9.Office`) and Team ID evidence.
- Apple system apps are hidden from the uninstall list; third-party apps only.

### Changed
- Leftover rows now show why they matched and whether they are safe or need confirmation.
- `THIRD_PARTY_NOTICES.md` records AppCleaner as behavior-only inspiration (no code used) alongside the existing PureMac MIT reference.

 - 2026-12-14
### Added
- Native Quick Look preview for large files (space bar or eye button), using `QLPreviewPanel`.
- Row actions: preview, reveal in Finder, open with default app.
- App-aware short labels in large-file rows (e.g. "微信 · 聊天文件") instead of full paths; full path stays in the tooltip.
- Group title fallback for container/vendor folders.

### Changed
- Large-file discovery now uses a single `find -size` pass instead of enumerating every file in Swift; cold scan dropped from ~90s to ~10s and avoids duplicate scans.
- Large-file results are capped at 2,000 items.

### Fixed
- Repeated `bigFiles` requests when the page first opened.
- JSON bridge failures are now logged instead of failing silently.

 - 2026-12-13
### Added
- Scan coverage: app container caches and logs, browser roots (Safari/Chrome/Edge/Firefox/Brave/Opera/Vivaldi/Arc/Orion), developer caches (Xcode, Homebrew, npm, Yarn, pnpm, CocoaPods, pip, Gradle, Composer), iOS update files, Xcode archives, simulator data, and iOS backups.
- Read-only **App Data** inventory: per-app container sizes (chat history, documents, databases) shown in a separate modal and never included in the safe-selection total.
- Category colors and icons for all new scan groups.

### Fixed
- Double counting between system, browser, and developer caches.
- Several categories measured whole roots instead of individual targets.
- Bundle version is injected at build time; packages no longer report 1.1.0.

### Compatibility
- Universal binary (arm64 + x86_64), deployment target macOS 13.0, dynamic home and application paths, no machine-specific IDs.

## [1.1.8] - 2026-12-13
### Changed
- Large files: group headers describe the type of data (chat files, cache, application data, logs) instead of showing raw paths.

## [1.1.7] - 2026-12-13
### Added
- Large files: resolve the owning app for each path (container Bundle ID, known vendor directories, default opener for user documents) and show the app icon plus display name in group headers.
- File rows show the document icon for their type.

### Fixed
- Misleading owners such as TextEdit/Preview for cache files; prefer container app or vendor app.

## [1.1.6] - 2026-12-13
### Added
- History: **Select all** and one-click **Clean safe items**, with safe items pre-selected on first load.

### Changed
- Large files: type filters and select-visible now auto-expand matching groups.
- Repository: complete third-party provenance, security, privacy, and release policies.

## [1.1.5] - 2026-12-13

### Added
- History: **Select safe items** and **Clear selection** bulk actions.
- Large files: automatic type classification by extension, multi-select type filters, **Select visible**, and **Clear**.

### Changed
- Large files header wraps correctly on narrow windows; groups auto-expand while a filter is active.
- Repository documentation rewritten for release use; privacy and security policies added.
- Removed sample screenshots and name mappings that could expose a specific machine's inventory.

## [1.1.4]
### Added
- Persisted `Bundle ID → display name` map to improve names for previously seen apps.
- Readable Bundle-ID fallback (`com.microsoft.outlook` → `Microsoft Outlook`).

### Fixed
- Duplicate leftover requests, ordering, and long first-paint on the history page.

## [1.1.3]
### Fixed
- Real application names in history; installed app filtering; leftover scan performance.

## [1.1.2]
### Added
- Historical leftovers page for apps removed outside Sweep; uninstall entry point.

### Fixed
- Progress, cancellation, and empty states on long scans.

## [1.1.1]
### Fixed
- Explicit rescan; local state refresh after cleanup.

## [1.1.0]
### Added
- Administrator fallback for `root`-owned bundles; confirmation for running apps.
- Diagnostic log at `~/Library/Logs/Sweep.log`.

## [1.0.9]
### Added
- Full Disk Access detection and guidance banner.

## [1.0.8]
### Fixed
- Trash fallback chain (`trashItem` → Finder recycle → manual Trash → administrator move).
- Per-path failure reasons in the result card.

## [1.0.0]
### Added
- First public preview: smart clean, uninstall, leftovers, space, large files, settings.
