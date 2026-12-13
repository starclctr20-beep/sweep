# Security Policy

## Supported versions

| Version | Supported |
| --- | --- |
| 1.1.x | Yes |
| < 1.1 | No |

## Reporting a vulnerability

Please use GitHub **Security Advisories** ("Report a vulnerability" on the repository Security tab). Do not open a public issue for an unfixed vulnerability.

Include:

- Sweep version and macOS version
- Reproduction steps
- Impact (data loss, privilege escalation, unexpected deletion, etc.)
- Whether Full Disk Access or an administrator prompt was involved

We aim to acknowledge reports within 5 business days.

## Security model

Sweep runs as the current user. It does not install a privileged helper, does not run a background daemon, and does not keep credentials.

- Cleanup uses `FileManager.trashItem` and fallbacks that move files to `~/.Trash`. It does not call `rm` on user data.
- Uninstall may prompt for administrator authorization to move a `root`-owned app bundle. If the prompt is cancelled, the operation fails visibly.
- The UI is a bundled WKWebView loading local files only (`file://`). No remote content is loaded into the privileged app process.
- The update check is a single HTTPS GET to `api.github.com` and performs no download or execution.

## Out of scope

- Apps protected by System Integrity Protection (SIP)
- Data recovery after the 30-day undo window
- Modifications made by other tools to the same files
- Gatekeeper warnings caused by the absence of notarization

## Hardening expectations

If you find that Sweep:

1. deletes a path without an explicit confirmation,
2. follows symlinks outside an approved path,
3. escalates privileges without a system prompt, or
4. executes remote code,

treat it as a security issue and report it privately.
