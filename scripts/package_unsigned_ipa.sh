#!/usr/bin/env bash
set -euo pipefail

APP_PATH="${1:?Usage: package_unsigned_ipa.sh <path/to/StormScope.app> [version] [out_dir]}"
VERSION="${2:-1.0.0}"
OUT_DIR="${3:-dist}"

if [[ ! -d "$APP_PATH" ]]; then
  echo "ERROR: App bundle not found at $APP_PATH" >&2
  exit 1
fi

APP_NAME="$(basename "$APP_PATH" .app)"
BIN_PATH="${APP_PATH}/${APP_NAME}"
if [[ ! -f "$BIN_PATH" ]]; then
  echo "ERROR: Executable not found at $BIN_PATH" >&2
  exit 1
fi

echo "Verifying binary architecture:"
file "$BIN_PATH"
if command -v lipo >/dev/null 2>&1; then
  lipo -info "$BIN_PATH"
fi

echo "Checking embedded extensions:"
if [[ -d "${APP_PATH}/PlugIns" ]]; then
  ls -la "${APP_PATH}/PlugIns"
else
  echo "::warning::No PlugIns directory found inside ${APP_PATH}"
fi

STAGE_DIR="$(mktemp -d)"
trap 'rm -rf "$STAGE_DIR"' EXIT

mkdir -p "${STAGE_DIR}/Payload" "$OUT_DIR"
if command -v ditto >/dev/null 2>&1; then
  ditto "$APP_PATH" "${STAGE_DIR}/Payload/${APP_NAME}.app"
else
  cp -R "$APP_PATH" "${STAGE_DIR}/Payload/${APP_NAME}.app"
fi

# Remove any stray extended attribute / code signature artifacts from unsigned staging
rm -rf "${STAGE_DIR}/Payload/${APP_NAME}.app/_CodeSignature" \
       "${STAGE_DIR}/Payload/${APP_NAME}.app/embedded.mobileprovision"
find "${STAGE_DIR}/Payload" -name "_CodeSignature" -type d -exec rm -rf {} + 2>/dev/null || true

IPA_NAME="${APP_NAME}-${VERSION}-unsigned.ipa"
OUT_ABS="$(cd "$OUT_DIR" && pwd)"
IPA_PATH="${OUT_ABS}/${IPA_NAME}"
rm -f "$IPA_PATH"

(cd "$STAGE_DIR" && zip -qry -9 "$IPA_PATH" Payload)
unzip -tq "$IPA_PATH"

if command -v shasum >/dev/null 2>&1; then
  (cd "$OUT_ABS" && shasum -a 256 "$IPA_NAME" > "${IPA_NAME}.sha256")
else
  (cd "$OUT_ABS" && sha256sum "$IPA_NAME" > "${IPA_NAME}.sha256")
fi

echo "Packaged: $(ls -lh "$IPA_PATH")"
cat "${IPA_PATH}.sha256"
