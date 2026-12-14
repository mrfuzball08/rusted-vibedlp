#!/usr/bin/env bash
set -euo pipefail
format=$1
case "$format" in
    deb)
        export DEBIAN_FRONTEND=noninteractive
        apt-get update
        apt-get install -y --no-install-recommends build-essential ca-certificates curl dpkg-dev python3
        ;;
    rpm)
        dnf install -y gcc ca-certificates curl python3 rpm-build redhat-rpm-config
        ;;
    arch)
        pacman -Syu --noconfirm --needed rust python
        ;;
esac

mkdir -p /build
tar -xzf /output/source.tar.gz -C /build
cd /build/vibedlp
if [[ $format == arch ]]; then
    useradd -m builder
    chown -R builder:builder /build
    runuser -u builder -- env VIBEDLP_MAKEPKG_FLAG=--nodeps bash packaging/linux/native.sh arch
    pacman -U --noconfirm dist/packages/*.pkg.tar.zst
else
    curl -fsSL https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain "$RUST_VERSION"
    export PATH="/root/.cargo/bin:$PATH"
    cargo test --release --locked
    bash packaging/linux/native.sh "$format"
    if [[ $format == rpm ]]; then
        dnf install -y --setopt=install_weak_deps=False dist/packages/*.rpm
    else
        apt-get install -y --no-install-recommends ./dist/packages/*.deb
    fi
fi
command -v vibedlp
test -r /usr/share/applications/io.github.mrfuzball08.VibeDLP.desktop
python3 packaging/smoke.py /usr/bin
profile="$HOME/.config/vibedlp"
downloads="$HOME/Downloads"
mkdir -p "$profile" "$downloads"
printf '{"theme":"nord","destination":"%s"}\n' "$downloads" > "$profile/settings.json"
touch "$downloads/keep.mp4"
settings_hash=$(sha256sum "$profile/settings.json")
case "$format" in
    deb) dpkg -i dist/packages/*.deb ;;
    rpm) rpm -U --replacepkgs dist/packages/*.rpm ;;
    arch) pacman -U --noconfirm dist/packages/*.pkg.tar.zst ;;
esac
printf '%s\n' "$settings_hash" | sha256sum -c -
case "$format" in
    deb) apt-get remove -y vibedlp ;;
    rpm) dnf remove -y vibedlp ;;
    arch) pacman -R --noconfirm vibedlp ;;
esac
printf '%s\n' "$settings_hash" | sha256sum -c -
test -f "$downloads/keep.mp4"
if command -v vibedlp; then
    echo 'El binario sigue presente después de desinstalar.' >&2
    exit 1
fi
cp -r dist/packages /output/
chown -R --reference=/output /output/packages
chmod -R a+rX /output/packages
