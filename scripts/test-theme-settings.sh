#!/bin/bash
# Build first with scripts/build-saver.sh. Tests use isolated preferences.
# Optional first argument: the Xcode Debug products directory.
set -euo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PRODUCTS="${1:-}"
if [[ -z "$PRODUCTS" ]]; then
  PRODUCTS="$(xcodebuild -project "$REPO/AppexSaverMinimal.xcodeproj" -scheme AppexSaverMinimal -configuration Debug \
    -showBuildSettings 2>/dev/null | awk '/ BUILT_PRODUCTS_DIR = / {print $3; exit}')"
fi
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
xcrun swiftc -O -I "$PRODUCTS" -module-cache-path "$WORK/module-cache" \
  "$REPO/AppexSaverMinimal/Helpers/Logger.swift" \
  "$REPO/AppexSaverMinimal/SaverTheme.swift" \
  "$REPO/AppexSaverMinimal/SaverSettings.swift" \
  "$REPO/AppexSaverMinimal/SaverSettingsWriter.swift" \
  "$REPO/AppexSaverMinimal/SettingsPanelView.swift" \
  "$REPO/tests/ThemeSettingsTests.swift" \
  "$PRODUCTS/SwiftTerm.o" -o "$WORK/theme-tests"
"$WORK/theme-tests" "$PRODUCTS/AppexSaverMinimal.app/Contents/Resources/tslime"
