# Third-Party Notices

Sweep is an independent implementation. It contains no third-party source code and bundles no third-party binaries.

## Platform frameworks

AppKit, WebKit, Foundation, and Security are Apple system frameworks, used under the macOS SDK license.

## Design references

The following open/source-available projects were reviewed for behavior and UX patterns. No code, assets, or rule tables were copied.

| Project | License | What was referenced |
| --- | --- | --- |
| [Pearcleaner](https://github.com/alienator88/Pearcleaner) | Custom source-available license (see upstream) | Privileged-removal UX, privileged helper requirement, undo concepts |
| [MacOSCleaner](https://github.com/AlexTkDev/MacOSCleaner) | Custom source-available license (see upstream) | Quit → bootout → Trash pipeline, evidence-based leftover matching |
| [mac-uninstaller](https://github.com/velofy/mac-uninstaller) | MIT | Trash-only uninstaller baseline |

License texts remain with their respective projects. Their names are used descriptively and do not imply endorsement.

## Names and trademarks

- Apple, macOS, Mac, Finder, Xcode are trademarks of Apple Inc.
- All other product names are trademarks of their respective owners. They are referenced only to describe compatibility or file locations.

## Icons

Application artwork in the repository is original. Third-party app icons are not bundled; the app displays icons provided by macOS at runtime.
