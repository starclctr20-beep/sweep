# Changelog

All notable changes to Sweep are documented here. The format follows Keep a Changelog; versions follow SemVer.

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
