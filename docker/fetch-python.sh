#!/bin/sh
# Install one linux driver interpreter per version, so cross-built wheels carry
# the right tags, plus the macOS headers those builds compile against.
set -eu

base=https://github.com/astral-sh/python-build-standalone/releases/download

while read -r minor version release _nuget; do
    case "$minor" in '' | \#*) continue ;; esac

    mkdir -p /opt/py /opt/macos-python
    curl -fsSL "$base/$release/cpython-$version+$release-x86_64-unknown-linux-gnu-install_only.tar.gz" \
        | tar -C /tmp -xz
    mv /tmp/python "/opt/py/$minor"
    "/opt/py/$minor/bin/python3" -m pip install -q --upgrade pip Cython setuptools wheel

    for arch in aarch64 x86_64; do
        mkdir -p "/opt/macos-python/$arch"
        curl -fsSL "$base/$release/cpython-$version+$release-$arch-apple-darwin-install_only.tar.gz" \
            | tar -C /tmp -xz
        mv "/tmp/python/include/python$minor" "/opt/macos-python/$arch/$minor"
        rm -rf /tmp/python
    done
done < /tmp/versions.txt
