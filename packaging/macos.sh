#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

id=io.github.mrfuzball08.VibeDLP
version=$(python3 packaging/package.py version)
arch=$(uname -m)
export MACOSX_DEPLOYMENT_TARGET=13.0
mkdir -p dist/packages
workspace=$(mktemp -d "$PWD/dist/macos.XXXXXX")
trap 'rm -rf "$workspace"' EXIT
app="$workspace/image/VibeDLP.app"
contents="$app/Contents"
mkdir -p "$contents"/{MacOS,Resources}
cargo test --release --locked
cargo build --locked --release
install -m755 target/release/vibedlp "$contents/MacOS/vibedlp"
python3 packaging/package.py python-tools macos "$contents/MacOS"
cp -R dist/media/licenses "$contents/Resources/licenses"
install -m755 dist/media/bin/ffmpeg dist/media/bin/ffprobe "$contents/MacOS/"
python3 packaging/package.py notices "$contents/Resources/licenses"
cp LICENSE "$contents/Resources/licenses/VibeDLP-GPL-3.0.txt"
python3 packaging/smoke.py "$contents/MacOS"

iconset="$workspace/VibeDLP.iconset"
mkdir "$iconset"
for size in 16 32 128 256 512; do
    magick -background none ui/icons/brand.svg -resize "${size}x${size}" "$iconset/icon_${size}x${size}.png"
    magick -background none ui/icons/brand.svg -resize "$((size * 2))x$((size * 2))" "$iconset/icon_${size}x${size}@2x.png"
done
iconutil -c icns "$iconset" -o "$contents/Resources/VibeDLP.icns"
python3 - "$contents/Info.plist" "$id" "$version" <<'PY'
import plistlib
import sys
from pathlib import Path
path, app_id, version = sys.argv[1:]
Path(path).write_bytes(plistlib.dumps({
    "CFBundleIdentifier": app_id,
    "CFBundleName": "VibeDLP",
    "CFBundleExecutable": "vibedlp",
    "CFBundlePackageType": "APPL",
    "CFBundleIconFile": "VibeDLP.icns",
    "CFBundleVersion": version,
    "CFBundleShortVersionString": version,
    "LSMinimumSystemVersion": "13.0",
    "NSHighResolutionCapable": True,
}))
PY

identity=-
sign_options=()
if [[ ${VIBEDLP_MACOS_SIGN:-} == true ]]; then
    identity=${APPLE_SIGN_IDENTITY:?}
    sign_options=(--options runtime --timestamp)
fi
for tool in ffmpeg ffprobe; do
    codesign --force --sign "$identity" ${sign_options[@]+"${sign_options[@]}"} "$contents/MacOS/$tool"
done
# PyInstaller signs its embedded Mach-O files when invoked with the signing identity.
if [[ $identity == - ]]; then
    codesign --force --sign - "$contents/MacOS/yt-dlp"
fi
codesign --force --sign "$identity" ${sign_options[@]+"${sign_options[@]}"} "$app"
codesign --verify --deep --strict "$app"
ln -s /Applications "$workspace/image/Applications"
dmg="$PWD/dist/packages/VibeDLP-$version-macos-$arch.dmg"
hdiutil create -ov -fs HFS+ -format UDZO -volname VibeDLP -srcfolder "$workspace/image" "$dmg"
if [[ $identity != - ]]; then
    codesign --force --timestamp --sign "$identity" "$dmg"
    xcrun notarytool submit "$dmg" --wait --key "${APPLE_NOTARY_KEY:?}" \
        --key-id "${APPLE_NOTARY_KEY_ID:?}" --issuer "${APPLE_NOTARY_ISSUER:?}"
    xcrun stapler staple "$dmg"
    xcrun stapler validate "$dmg"
    spctl --assess --type open --context context:primary-signature "$dmg"
fi
