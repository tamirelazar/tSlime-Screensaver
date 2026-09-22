#!/bin/bash
# Exercise the real TerminalManager/SwiftTerm geometry and PTY in an unordered
# NSWindow. Does not launch the saver or change the user's preferences.
set -euo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PRODUCTS="${1:-}"
if [[ -z "$PRODUCTS" ]]; then
  PRODUCTS="$(xcodebuild -project "$REPO/AppexSaverMinimal.xcodeproj" -scheme AppexSaverMinimal -configuration Debug \
    -showBuildSettings 2>/dev/null | awk '/ BUILT_PRODUCTS_DIR = / {print $3; exit}')"
fi
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
SOURCES=("$REPO/AppexSaverMinimal/Helpers/Logger.swift"
         "$REPO/AppexSaverMinimal/SaverSettings.swift"
         "$REPO/AppexSaverMinimal/BrailleFonts.swift"
         "$REPO/AppexSaverMinimal/TerminalManager.swift")
# The theme work can be present before it lands on wayfinder/look.
if [[ -f "$REPO/AppexSaverMinimal/SaverTheme.swift" ]]; then
  SOURCES+=("$REPO/AppexSaverMinimal/SaverTheme.swift")
fi
xcrun swiftc -Onone -g -I "$PRODUCTS" -module-cache-path "$REPO/.build/thumbnail-test-module-cache" \
  "${SOURCES[@]}" "$REPO/tests/ThumbnailGridTests.swift" "$PRODUCTS/SwiftTerm.o" \
  -o "$WORK/thumbnail-tests"
"$WORK/thumbnail-tests" "$REPO/Fonts"
