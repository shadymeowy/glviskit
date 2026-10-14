#!/bin/sh
# Cross-build the library for one target that cannot be built natively.
# Run through docker/build.sh.
set -eu

target=$1

cmake -S . -B "build/$target" -G Ninja \
    -DCMAKE_TOOLCHAIN_FILE="cmake/platform/$target.cmake" \
    -DCMAKE_BUILD_TYPE=Release -DGLVISKIT_BUILD_STATIC_BUNDLE=ON
cmake --build "build/$target" --target glviskit_c glviskit_c_static
