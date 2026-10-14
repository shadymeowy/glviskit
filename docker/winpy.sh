#!/bin/sh
# Fetch the Windows CPython headers and import libraries. python.org publishes
# them as nuget packages, which are just zips.
#
#   docker/winpy.sh build/winpy
set -eu

out=$1
table=$(dirname "$0")/versions.txt

while read -r minor _version _release nuget; do
    case "$minor" in '' | \#*) continue ;; esac
    [ -f "$out/$minor/tools/include/Python.h" ] && continue

    mkdir -p "$out/$minor"
    curl -fsSL "https://api.nuget.org/v3-flatcontainer/python/${nuget}/python.${nuget}.nupkg" \
        -o "$out/$minor/python.nupkg"
    ( cd "$out/$minor" && unzip -qo python.nupkg && rm -f python.nupkg )
done < "$table"
