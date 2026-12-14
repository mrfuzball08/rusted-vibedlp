#!/usr/bin/env bash
set -euo pipefail

prefix=$1
binary=$2
id=io.github.mrfuzball08.VibeDLP
install -Dm755 "$binary" "$prefix/bin/vibedlp"
if [[ ${3:-} != deb ]]; then
    install -Dm644 LICENSE "$prefix/share/licenses/vibedlp/LICENSE"
fi
install -Dm644 "packaging/linux/$id.desktop" "$prefix/share/applications/$id.desktop"
install -Dm644 "packaging/linux/$id.metainfo.xml" "$prefix/share/metainfo/$id.metainfo.xml"
install -Dm644 ui/icons/brand.svg "$prefix/share/icons/hicolor/scalable/apps/$id.svg"
