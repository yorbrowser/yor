#!/bin/bash
# publish-packages.sh <version> [folder]: makes the lists of packages.yorbrowser.com for a published release, signs them with the key
# "Yor packages" of this computer, and pushes them to yorbrowser/packages, which Dokploy deploys. DRY=1: no push.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:?usage: $0 <version> [folder]}" TO="${2:-$HOME/Projets/yor-packages}"
key="$(gpg --batch --with-colons --list-secret-keys "=Yor packages" 2>/dev/null | awk -F: '$1 == "fpr" { print $10; exit }')"
[ -n "$key" ] || { echo 'No key yet. Once, in a terminal: gpg --quick-gen-key "Yor packages" ed25519 sign never' >&2; exit 1; }
[ -d "$TO/.git" ] || git clone -q https://github.com/yorbrowser/packages.git "$TO"
[ -z "$(git -C "$TO" status --porcelain)" ] || { echo "$TO has changes that aren't committed" >&2; exit 1; }
[ -n "${DRY:-}" ] || git -C "$TO" pull -q --ff-only
"$REPO/scripts/package-repositories.sh" "$VERSION" "$TO" "$key"
! grep -rlq "PRIVATE KEY" "$TO" --exclude-dir=.git || { echo "a private key is in $TO: nothing was sent" >&2; exit 1; }
git -C "$TO" add -A; git -C "$TO" diff --cached --quiet || git -C "$TO" commit -qm "Yor $VERSION"
[ -n "${DRY:-}" ] || git -C "$TO" push -q origin HEAD:main
echo "Yor $VERSION is in $TO${DRY:+, not sent}"
