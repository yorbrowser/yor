#!/bin/bash
# make-desktop-icons.sh: Yor's icon (desktop/brand/icon.svg) as the pictures the launchers, yor.exe, the installer, Chromium's pages and
# Settings ▸ Design ▸ App Icon take. Needs rsvg-convert.
set -euo pipefail
cd "$(dirname "$0")/.."
for size in 16 24 32 48 64 128 256; do rsvg-convert -w "$size" -h "$size" desktop/brand/icon.svg -o "engine/chromium/branding/desktop/$size.png"; done
rsvg-convert -w 512 -h 512 desktop/brand/icon.svg -o desktop/brand/icons/original.png
