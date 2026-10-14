#!/bin/sh
# Build the library natively for one linux target, inside the image that
# target's wheel is tagged for. Run through docker/build.sh.
set -eu

target=$1

cmake -S . -B "build/$target" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DGLVISKIT_BUILD_STATIC_BUNDLE=ON
cmake --build "build/$target" --target glviskit_c glviskit_c_static
