#!/bin/bash
# test-desktop-secrets.sh: the store for the person's keys (desktop/shell/Secrets.swift) on a real keyring, GNOME's, made for this
# run in a container: this computer's is never asked. And with none, where a key is known until Yor quits. Every key is made up.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
IMAGE=cra-shell-linux:swift-6.4.4-jammy
podman image exists "$IMAGE" || { echo "run scripts/test-desktop-shell.sh first"; exit 1; }
podman image exists "$IMAGE-keyring" || podman build -t "$IMAGE-keyring" - <<END
FROM $IMAGE
RUN apt-get update && apt-get install -y --no-install-recommends dbus gnome-keyring libsecret-1-0 && rm -rf /var/lib/apt/lists/*
END
podman run --rm --init --network none --userns=keep-id -e HOME=/tmp/home -e CRA_RESOURCES=/src/resources -v "$REPO":/src:z -w /src "$IMAGE-keyring" bash -euo pipefail -c '
  flags=(--scratch-path .build/desktop -Xswiftc -DCRA_DESKTOP -Xswiftc -no-toolchain-stdlib-rpath)
  swift build "${flags[@]}" --product YorShell
  lib="$(swift build "${flags[@]}" --show-bin-path)"
  export LD_LIBRARY_PATH="$(dirname "$(dirname "$(readlink -f "$(command -v swift)")")")/lib/swift/linux"
  export CRA_DATA_DIR=/tmp/data XDG_RUNTIME_DIR=/tmp/run; mkdir -p -m 700 /tmp/home /tmp/data /tmp/run
  echo "{\"hasSeenImportPrompt\": true}" > /tmp/data/settings.json
  clang++ -std=c++20 -Wall -Werror desktop/tests/shell_test.cc -L"$lib" -lYorShell -Wl,-rpath,"$lib" -o /tmp/shell_test
  # No bus, so no keyring.
  env -u DBUS_SESSION_BUS_ADDRESS /tmp/shell_test secrets session
  dbus-run-session -- bash -euo pipefail -c "
    printf a-made-up-password | gnome-keyring-daemon --unlock --components=secrets > /dev/null
    /tmp/shell_test secrets save
    /tmp/shell_test secrets again"
  # Nowhere as it is, in the files of Yor and in those of the keyring.
  ! grep -raq "made-up-0123456789" /tmp/data /tmp/home || { echo "FAILED: a key is in a file as it is"; exit 1; }
  ls /tmp/home/.local/share/keyrings/*.keyring > /dev/null || { echo "FAILED: the keyring kept nothing"; exit 1; }
  echo "no key in any file: ok"'
