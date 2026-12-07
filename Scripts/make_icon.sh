#!/bin/bash
# AppIcon.icns 생성: make_icon.sh <출력 디렉터리>
set -euo pipefail
OUT="${1:-build}"
HERE="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$OUT"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

xcrun swift "$HERE/make_icon.swift" "$TMP/icon_1024.png"

ICONSET="$TMP/AppIcon.iconset"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
    sips -z $size $size "$TMP/icon_1024.png" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z $double $double "$TMP/icon_1024.png" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$OUT/AppIcon.icns"
echo "아이콘: $OUT/AppIcon.icns"
