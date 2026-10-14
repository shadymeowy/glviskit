#!/bin/sh
# Build every wheel from the libraries docker/build.sh produced, for every
# version in docker/versions.txt.
#
# The linux wheels are built by their target image's own gcc so the glibc floor
# and C++ runtime match auditwheel's expectations. The windows and macos wheels
# are cross-built with zig, each driven by a matching standalone CPython so the
# tags are right. Newer setuptools links C++ extensions with LDCXXSHARED rather
# than LDSHARED, so both are set or the host python's linux flags leak in.
# The macOS link names the SDK library path rather than --sysroot, which zig
# would also apply to GLVISKIT_LIB_DIR, and leaves the python symbols for the
# interpreter to resolve as a real macOS python would.
set -eu
cd "$(dirname "$0")/.."

: "${MACOS_SDK:?set MACOS_SDK to a macOS SDK directory}"
SRC="-v $PWD:/src:z -w /src"
WINPY=${WINPY:-build/winpy}
VERSIONS=$(sed 's/#.*//' docker/versions.txt | awk 'NF {print $1}')
mkdir -p dist/wheels

wheel_linux() {  # image, platform flag, bundle
    docker run --rm $SRC $2 "$1" sh -c "
        set -eu
        for minor in $VERSIONS; do
            tag=cp\$(echo \$minor | tr -d .)
            py=/opt/python/\$tag-\$tag/bin/python
            [ -x \$py ] || { echo \"  \$minor: not in this image, skipping\"; continue; }
            echo \"  \$minor\"
            \$py -m pip install -q --upgrade pip Cython setuptools wheel
            rm -rf wheelhouse build/temp.* build/lib.* build/bdist.* python/src/glviskit.cpp
            GLVISKIT_LIB_DIR=/src/build/$3 \$py -m pip wheel . \
                --no-deps --no-build-isolation --no-cache-dir -w wheelhouse >/dev/null
            auditwheel repair wheelhouse/*.whl -w dist/wheels >/dev/null
        done"
}

echo "==> manylinux x86_64";  wheel_linux glviskit-manylinux        ""                       x86_64-unknown-linux-gnu
echo "==> musllinux x86_64";  wheel_linux glviskit-musllinux        ""                       x86_64-unknown-linux-musl
echo "==> manylinux aarch64"; wheel_linux glviskit-manylinux-arm64  "--platform linux/arm64" aarch64-unknown-linux-gnu
echo "==> musllinux aarch64"; wheel_linux glviskit-musllinux-arm64  "--platform linux/arm64" aarch64-unknown-linux-musl

echo "==> win_amd64"
docker/winpy.sh "$WINPY"
docker run --rm $SRC -v "$PWD/$WINPY":/winpy:ro,z glviskit-cross sh -c "
    set -eu
    export CC='zig cc -target x86_64-windows-gnu' CXX='zig c++ -target x86_64-windows-gnu'
    export LDSHARED='zig c++ -target x86_64-windows-gnu -shared'
    export LDCXXSHARED=\"\$LDSHARED\"
    export _PYTHON_HOST_PLATFORM=win-amd64 GLVISKIT_TARGET_PLATFORM=win32
    export GLVISKIT_LIB_DIR=/src/build/x86_64-pc-windows-gnu
    for minor in $VERSIONS; do
        echo \"  \$minor\"
        flat=\$(echo \$minor | tr -d .)
        export SETUPTOOLS_EXT_SUFFIX=.cp\$flat-win_amd64.pyd
        export GLVISKIT_PYTHON_INCLUDE=/winpy/\$minor/tools/include
        export GLVISKIT_PYTHON_LIBDIR=/winpy/\$minor/tools/libs
        export GLVISKIT_PYTHON_LIB=python\$flat
        rm -rf build/temp.* build/lib.* build/bdist.* python/src/glviskit.cpp
        /opt/py/\$minor/bin/python3 -m pip wheel . \
            --no-deps --no-build-isolation --no-cache-dir -w dist/wheels >/dev/null
    done"

wheel_macos() {  # arch, zig target, deployment target, host platform, wheel arch, final tag
    docker run --rm $SRC -v "$MACOS_SDK":/macos-sdk:ro,z glviskit-cross sh -c "
        set -eu
        SDKR=/macos-sdk; FW=\$SDKR/System/Library/Frameworks
        INC=\"-isystem \$SDKR/usr/include -iframework \$FW\"
        export MACOSX_DEPLOYMENT_TARGET=$3 _PYTHON_HOST_PLATFORM=$4
        export CC=\"zig cc -target $2 \$INC\" CXX=\"zig c++ -target $2 \$INC\"
        export LDSHARED=\"zig c++ -target $2 \$INC -L\$SDKR/usr/lib -F\$FW -shared -undefined dynamic_lookup\"
        export LDCXXSHARED=\"\$LDSHARED\"
        export GLVISKIT_TARGET_PLATFORM=darwin
        export GLVISKIT_LIB_DIR=/src/build/$1-apple-darwin
        for minor in $VERSIONS; do
            echo \"  \$minor\"
            flat=\$(echo \$minor | tr -d .)
            export SETUPTOOLS_EXT_SUFFIX=.cpython-\$flat-darwin.so
            export GLVISKIT_PYTHON_INCLUDE=/opt/macos-python/$1/\$minor
            rm -rf build/temp.* build/lib.* build/bdist.* python/src/glviskit.cpp
            /opt/py/\$minor/bin/python3 -m pip wheel . \
                --no-deps --no-build-isolation --no-cache-dir -w dist/wheels >/dev/null
            ( cd dist/wheels && /opt/py/\$minor/bin/python3 -m wheel tags \
                --remove --platform-tag $6 *cp\$flat*macosx*_$5.whl >/dev/null )
        done"
}

# the standalone interpreters report a 13.0 floor; the library needs far less
echo "==> macosx arm64";  wheel_macos aarch64 aarch64-macos.11.0 11.0  macosx-11.0-arm64   arm64  macosx_11_0_arm64
echo "==> macosx x86_64"; wheel_macos x86_64  x86_64-macos.10.15 10.15 macosx-10.15-x86_64 x86_64 macosx_10_15_x86_64

ls -1 dist/wheels | wc -l
