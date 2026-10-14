#!/bin/sh
# Build libglviskit_c for every target. docker/build-wheels.sh turns these into
# wheels afterwards.
#
#   MACOS_SDK=~/MacOSX15.5.sdk docker/build.sh
#
# Each linux target builds natively in the image its wheel is tagged for, so the
# glibc floor and the C++ runtime always match auditwheel's expectations; that
# means aarch64 linux runs emulated. Windows and macOS are cross-compiled.
set -eu
cd "$(dirname "$0")/.."

: "${MACOS_SDK:?set MACOS_SDK to a macOS SDK directory}"

docker build -t glviskit-cross -f docker/Dockerfile.cross docker/
docker build -t glviskit-manylinux -f docker/Dockerfile.manylinux docker/
docker build -t glviskit-musllinux -f docker/Dockerfile.musllinux docker/
docker build -t glviskit-manylinux-arm64 --platform linux/arm64 \
    --build-arg BASE=quay.io/pypa/manylinux_2_28_aarch64 -f docker/Dockerfile.manylinux docker/
docker build -t glviskit-musllinux-arm64 --platform linux/arm64 \
    --build-arg BASE=quay.io/pypa/musllinux_1_2_aarch64 -f docker/Dockerfile.musllinux docker/

echo "==> x86_64-unknown-linux-gnu"
docker run --rm -v "$PWD":/src:z -w /src glviskit-manylinux \
    tools/build-native.sh x86_64-unknown-linux-gnu

echo "==> x86_64-unknown-linux-musl"
docker run --rm -v "$PWD":/src:z -w /src glviskit-musllinux \
    tools/build-native.sh x86_64-unknown-linux-musl

echo "==> aarch64-unknown-linux-gnu"
docker run --rm --platform linux/arm64 -v "$PWD":/src:z -w /src glviskit-manylinux-arm64 \
    tools/build-native.sh aarch64-unknown-linux-gnu

echo "==> aarch64-unknown-linux-musl"
docker run --rm --platform linux/arm64 -v "$PWD":/src:z -w /src glviskit-musllinux-arm64 \
    tools/build-native.sh aarch64-unknown-linux-musl

echo "==> x86_64-pc-windows-gnu"
docker run --rm -v "$PWD":/src:z -w /src glviskit-cross \
    tools/build-cross.sh x86_64-pc-windows-gnu
tools/gen_import_lib.sh build/x86_64-pc-windows-gnu/libglviskit_c.dll \
    build/x86_64-pc-windows-gnu/glviskit_c.lib

echo "==> x86_64-apple-darwin"
docker run --rm -v "$PWD":/src:z -v "$MACOS_SDK":/macos-sdk:ro,z -e MACOS_SDK=/macos-sdk \
    -w /src glviskit-cross tools/build-cross.sh x86_64-apple-darwin

echo "==> aarch64-apple-darwin"
docker run --rm -v "$PWD":/src:z -v "$MACOS_SDK":/macos-sdk:ro,z -e MACOS_SDK=/macos-sdk \
    -w /src glviskit-cross tools/build-cross.sh aarch64-apple-darwin
