#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."

id=io.github.mrfuzball08.VibeDLP
version=$(python3 packaging/package.py version)
mkdir -p dist/packages
workspace=$(mktemp -d "$PWD/dist/flatpak.XXXXXX")
trap 'rm -rf "$workspace"' EXIT
source="$workspace/flatpak-source"
mkdir -p "$source/.cargo" "$source/dist/inputs"
cp -r Cargo.toml Cargo.lock build.rs LICENSE packaging src ui "$source"
(
    cd "$source"
    cargo vendor --locked --versioned-dirs vendor > .cargo/config.toml
)
python3 packaging/package.py fetch ffmpeg lame opus yt-dlp-wheel yt-dlp-ejs-wheel certifi-wheel node-linux-x64 |
    while IFS= read -r file; do cp "$file" "$source/dist/inputs/"; done
cp "packaging/linux/$id.json" "$workspace/"
builder=(flatpak-builder)
if ! command -v flatpak-builder >/dev/null; then
    builder=(flatpak run --filesystem="$workspace" org.flatpak.Builder//stable)
fi
"${builder[@]}" --force-clean --user --disable-rofiles-fuse --state-dir="$workspace/state" \
    --repo="$workspace/repo" "$workspace/build" "$workspace/$id.json"
flatpak build-bundle "$workspace/repo" "$workspace/VibeDLP-$version-linux-x86_64.flatpak" \
    "$id" --runtime-repo=https://dl.flathub.org/repo/flathub.flatpakrepo
mv "$workspace/VibeDLP-$version-linux-x86_64.flatpak" dist/packages/
