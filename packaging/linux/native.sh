#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."

format=${1:?Indica deb, rpm o arch}
version=$(python3 packaging/package.py version)
mkdir -p dist/packages
workspace=$(mktemp -d "$PWD/dist/$format.XXXXXX")
trap 'rm -rf "$workspace"' EXIT

case "$format" in
    deb)
        cargo build --release --locked
        root="$workspace/root"
        bash packaging/linux/install.sh "$root/usr" target/release/vibedlp deb
        strip --strip-unneeded "$root/usr/bin/vibedlp"
        install -d "$root/DEBIAN" "$root/usr/share/doc/vibedlp"
        printf '%s\n' 'VibeDLP contributors' 'License: GPL-3.0-or-later' \
            'See /usr/share/common-licenses/GPL-3 for the license text.' > "$root/usr/share/doc/vibedlp/copyright"
        mkdir -p "$workspace/debian"
        touch "$workspace/debian/control"
        shared=$(cd "$workspace" && dpkg-shlibdeps -O -e"$root/usr/bin/vibedlp")
        cat > "$root/DEBIAN/control" <<CONTROL
Package: vibedlp
Version: $version-1
Section: video
Priority: optional
Architecture: amd64
Maintainer: VibeDLP contributors <mrfuzball08@users.noreply.github.com>
Depends: ${shared#shlibs:Depends=}, yt-dlp, ffmpeg, fontconfig, libxkbcommon0, libx11-6, libxcursor1, libxi6, libxrandr2, libwayland-client0, xdg-utils, xdg-desktop-portal
Recommends: xdg-desktop-portal-gtk | xdg-desktop-portal-kde | zenity
Homepage: https://github.com/mrfuzball08/rusted-vibedlp
Description: Desktop video and audio downloads with yt-dlp
 Download videos, audio and playlists from a Spanish desktop interface.
CONTROL
        dpkg-deb --root-owner-group --build "$root" "dist/packages/vibedlp_${version}-1_amd64.deb"
        ;;
    rpm)
        cargo build --release --locked
        mkdir -p "$workspace"/{SOURCES,BUILD,RPMS,SRPMS,BUILDROOT}
        stage="$workspace/stage"
        mkdir -p "$stage"
        cp -r LICENSE packaging ui "$stage"
        install -m755 target/release/vibedlp "$stage/vibedlp"
        tar -czf "$workspace/SOURCES/vibedlp-$version-rpm-input.tar.gz" -C "$stage" .
        rpmbuild -bb --define "_topdir $workspace" --define "vibedlp_version $version" \
            --define 'debug_package %{nil}' --define '_binary_payload w6.zstdio' packaging/linux/vibedlp.spec
        cp "$workspace"/RPMS/x86_64/*.rpm dist/packages/
        ;;
    arch)
        sed "s/^pkgver=.*/pkgver=$version/" packaging/linux/PKGBUILD > "$workspace/PKGBUILD"
        python3 packaging/package.py snapshot "$workspace/vibedlp.tar.gz" vibedlp
        hash=$(sha256sum "$workspace/vibedlp.tar.gz")
        sed -i "s/^source=.*/source=('vibedlp.tar.gz')/; s/^sha256sums=.*/sha256sums=('${hash%% *}')/" "$workspace/PKGBUILD"
        export PKGDEST="$PWD/dist/packages"
        # The container installs the finished artifact afterwards to exercise dependency resolution.
        (cd "$workspace" && makepkg --clean --force "${VIBEDLP_MAKEPKG_FLAG:---syncdeps}")
        cp "$workspace/PKGBUILD" "dist/packages/PKGBUILD"
        cp "$workspace/vibedlp.tar.gz" "dist/packages/vibedlp.tar.gz"
        ;;
    *) echo "Formato desconocido: $format" >&2; exit 2 ;;
esac
