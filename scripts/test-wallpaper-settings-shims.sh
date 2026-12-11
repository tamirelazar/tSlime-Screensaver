#!/bin/bash
# ABI canary for the native Wallpaper provider's Settings model. Builds the
# extension's shims and settings provider with a test driver, then decodes the
# model through the live private WallpaperTypes types. Run after each macOS
# update. Needs no Xcode build and does not touch the installed app.
set -euo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
EXT="$REPO/AppexSaverMinimalWallpaperExtension"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
xcrun swiftc -O -parse-as-library -module-cache-path "$WORK/module-cache" \
  "$EXT/CodableShims.swift" \
  "$EXT/SettingsProvider.swift" \
  "$REPO/tests/WallpaperSettingsShimTests.swift" \
  -o "$WORK/wallpaper-settings-shim-tests"
"$WORK/wallpaper-settings-shim-tests"
