#!/bin/bash
# Test programs and copies of Cra that run behind other apps leave the keyboard with the app in front (scripts/keyboard-stays).
set -euo pipefail
cd "$(dirname "$0")/.."
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/cra-keyboard-tests.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
clang -fobjc-arc -framework AppKit Tests/KeyboardStaysTests.m -o "$TEST_DIR/keyboard-tests"
library="$(scripts/keyboard-stays/build.sh)"
DYLD_INSERT_LIBRARIES="$library" "$TEST_DIR/keyboard-tests"
DYLD_INSERT_LIBRARIES="$library" "$TEST_DIR/keyboard-tests" window
# The ones that open panels are started with it.
for script in test-capture-overlay test-floating-sidebar test-pip-overlay; do
  ! grep -nE '^[^#]*"\$TEST_DIR/[a-z-]+-tests"$' "scripts/$script.sh" | grep -v -e DYLD_INSERT_LIBRARIES -e " -o " || { echo "$script.sh starts its tests without scripts/keyboard-stays" >&2; exit 1; }
done
echo "Keyboard stays with the app in front: passed."
