#!/usr/bin/env bash
set -euo pipefail

OUT_FILE="CHECKSUMS.sha256"
HASHER="sha256sum"
if command -v shasum >/dev/null 2>&1; then
  HASHER="shasum -a 256"
fi

echo "# StormScope SHA-256 Checksums" > "$OUT_FILE"
echo "# Generated (UTC): $(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$OUT_FILE"

find . -type f \
  ! -path "./.git/*" \
  ! -path "./build/*" \
  ! -path "./CHECKSUMS.sha256" \
  ! -name "*.DS_Store" \
  | sort \
  | while read -r file; do
      $HASHER "$file" >> "$OUT_FILE"
    done

echo "Wrote $OUT_FILE ($(wc -l < "$OUT_FILE") lines)"
