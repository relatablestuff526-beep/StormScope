#!/usr/bin/env bash
set -euo pipefail

APP_PATH="${1:-build/DerivedData/Build/Products/Debug-iphonesimulator/StormScope.app}"
OUT_DIR="${2:-dist}"

if [[ ! -d "$APP_PATH" ]]; then
  echo "ERROR: Built app bundle not found at $APP_PATH" >&2
  exit 1
fi

mkdir -p "$OUT_DIR"
STAMP="$(date -u +%Y%m%d)"
ARCHIVE="${OUT_DIR}/StormScope-iOS-Simulator-${STAMP}.zip"

echo "Packaging simulator bundle: $ARCHIVE"
ditto -c -k --sequesterRsrc --keepParent "$APP_PATH" "$ARCHIVE" 2>/dev/null || (cd "$(dirname "$APP_PATH")" && zip -qr "$OLDPWD/$ARCHIVE" "$(basename "$APP_PATH")")

shasum -a 256 "$ARCHIVE" > "${ARCHIVE}.sha256" 2>/dev/null || sha256sum "$ARCHIVE" > "${ARCHIVE}.sha256"
echo "Done: $(ls -lh "$ARCHIVE")"
