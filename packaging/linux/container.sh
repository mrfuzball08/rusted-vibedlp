#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
format=$1
image=$2
engine=${CONTAINER_ENGINE:-docker}
mkdir -p dist/packages
workspace=$(mktemp -d "$PWD/dist/$format-container.XXXXXX")
trap 'rm -rf "$workspace"' EXIT
python3 packaging/package.py snapshot "$workspace/source.tar.gz" vibedlp
cp packaging/linux/container-build.sh "$workspace/build.sh"
"$engine" run --rm \
    -e "RUST_VERSION=${RUST_VERSION:-1.98.0}" \
    -e "CARGO_BUILD_JOBS=${CARGO_BUILD_JOBS:-4}" \
    -v "$workspace:/output:Z" "$image" bash /output/build.sh "$format"
cp -r "$workspace/packages/." dist/packages/
