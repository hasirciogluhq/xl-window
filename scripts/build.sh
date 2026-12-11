#!/bin/sh
# Builds an xl-window program with xlc and the stdlib of the package cache.
#
#   scripts/build.sh examples/window.xl [-o out] [--target TRIPLE] [--emit=obj] [other xlc flags]
#
# XLC names the compiler (default: xlc on PATH). XL_STD names the stdlib source directory
# (default: the xl-std of .xlang/cache that xlang.lock pins).
set -e
root=$(cd "$(dirname "$0")/.." && pwd)
xlc=${XLC:-xlc}
std=${XL_STD:-$root/.xlang/cache/github.com/hasirciogluhq/xl-std@v1.6.6/src}
if [ ! -d "$std" ]; then
    echo "build.sh: no stdlib at $std (run 'xl pkg install' or set XL_STD)" >&2
    exit 1
fi
exec "$xlc" -M "std=$std" --import std -DfeatureDefaultAllocator=true "$@"
