#!/usr/bin/env bash
set -euo pipefail

iconset=$1
brand=$(dirname "$0")/../ui/icons/brand.svg
renderer=magick
if ! command -v "$renderer" >/dev/null; then
    renderer=convert
fi

mkdir -p "$iconset"
for size in 16 32 128 256 512; do
    "$renderer" -background none "$brand" -resize "${size}x${size}" "$iconset/icon_${size}x${size}.png"
    doubled=$((size * 2))
    "$renderer" -background none "$brand" -resize "${doubled}x${doubled}" "$iconset/icon_${size}x${size}@2x.png"
done
