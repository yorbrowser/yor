#!/bin/bash
# Prints the path of stays.dylib (stays.c), built if it isn't yet. For a test program that opens panels:
#   DYLD_INSERT_LIBRARIES="$(scripts/keyboard-stays/build.sh)" "$TEST_DIR/capture-tests"
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"; source="$ROOT/scripts/keyboard-stays/stays.c"
out="$ROOT/build/scenario-helpers/stays-$(shasum "$source" | cut -c1-16).dylib"
if [ ! -f "$out" ]; then
  mkdir -p "${out%/*}"
  clang -dynamiclib -arch arm64 -arch x86_64 -framework CoreGraphics -Wl,-U,_SLSSetFrontProcessWithInfo "$source" -o "$out.$$"
  mv -f "$out.$$" "$out"
fi
echo "$out"
