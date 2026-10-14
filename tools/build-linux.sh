#!/bin/sh
# Build glviskit_c and its static bundle inside a manylinux or musllinux image.
#
#   docker run --rm -v "$PWD":/src -w /src quay.io/pypa/manylinux_2_28_x86_64 tools/build-linux.sh build
set -eu

if command -v dnf >/dev/null; then
    dnf install -y -q --setopt=install_weak_deps=False \
        libX11-devel libXext-devel libXrandr-devel libXcursor-devel libXi-devel \
        libXfixes-devel libxkbcommon-devel wayland-devel \
        mesa-libGL-devel mesa-libEGL-devel libdrm-devel mesa-libgbm-devel \
        systemd-devel alsa-lib-devel pulseaudio-libs-devel ninja-build
else
    apk add --no-cache -q \
        build-base cmake samurai linux-headers git \
        libx11-dev libxext-dev libxrandr-dev libxcursor-dev libxi-dev \
        libxfixes-dev libxkbcommon-dev wayland-dev wayland-protocols \
        mesa-dev libdrm-dev eudev-dev alsa-lib-dev pulseaudio-dev
fi

git config --global --add safe.directory '*'
cmake -S . -B "$1" -G Ninja -DCMAKE_BUILD_TYPE=Release \
    -DGLVISKIT_STATIC_RUNTIME=ON -DGLVISKIT_BUILD_STATIC_BUNDLE=ON
cmake --build "$1" --target glviskit_c glviskit_c_static
