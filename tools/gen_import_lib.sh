#!/bin/sh
# Turn a mingw built glviskit_c.dll into an import library MSVC can link against.
#
#   tools/gen_import_lib.sh <dll> <lib>
set -eu

dll=$1
lib=$2
def=$(mktemp)

printf 'LIBRARY glviskit_c.dll\nEXPORTS\n' > "$def"
llvm-readobj --coff-exports "$dll" | awk '/Name:/ { print "  " $2 }' >> "$def"
llvm-dlltool -m i386:x86-64 -d "$def" -l "$lib"
rm -f "$def"
