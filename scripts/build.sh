#!/usr/bin/env bash
# Build Sweep: render all screens with headless Chrome and assemble the static site.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

if [[ -z "${CHROME:-}" ]]; then
  for c in \
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
    "google-chrome" "google-chrome-stable" "chromium" "chromium-browser"; do
    if command -v "$c" >/dev/null 2>&1; then CHROME="$(command -v "$c")"; break; fi
    if [[ -x "$c" ]]; then CHROME="$c"; break; fi
  done
fi
if [[ -z "${CHROME:-}" ]]; then
  echo "Chrome not found. Set CHROME=/path/to/chrome" >&2
  exit 1
fi

SHOTS="combo clean uninstall leftover space bigfiles settings scan done"
rm -rf dist
mkdir -p dist/shots dist/design/styles dist/docs

for v in $SHOTS; do
  echo "render $v"
  tmp="$(mktemp -d)"
  "$CHROME" --headless=new --no-sandbox --disable-gpu --hide-scrollbars \
    --no-first-run --user-data-dir="$tmp" --force-device-scale-factor=2 \
    --window-size=1440,900 --virtual-time-budget=2500 \
    --screenshot="dist/shots/style-e-$v.png" \
    "file://$ROOT/design/styles/e-$v.html" >/dev/null 2>&1
  rm -rf "$tmp"
done

echo "render cover"
tmp="$(mktemp -d)"
"$CHROME" --headless=new --no-sandbox --disable-gpu --hide-scrollbars \
  --no-first-run --allow-file-access-from-files --user-data-dir="$tmp" \
  --force-device-scale-factor=1 --window-size=2400,3080 --virtual-time-budget=4000 \
  --screenshot="dist/shots/00-cover.png" \
  "file://$ROOT/design/cover2.html" >/dev/null 2>&1
rm -rf "$tmp"

cp design/styles/*.html design/styles/*.css dist/design/styles/
cp design/cover2.html dist/design/
cp 01-开源方案调研.md 02-开发设计方案.md README.md LICENSE dist/docs/ 2>/dev/null || true
cp README.md LICENSE dist/ 2>/dev/null || true
touch dist/.nojekyll

REPO_URL="${REPO_URL:-#}"
sed "s|__REPO_URL__|${REPO_URL}|g" site/index.html > dist/index.html

echo "done: dist/ ($(du -sh dist | cut -f1))"
