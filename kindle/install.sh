#!/usr/bin/env bash
# Copy the Kindle side of the dashboard to the Kindle over SSH.
# Usage (from the repo root, in Git Bash):  bash kindle/install.sh [ssh-host]
# The SSH host defaults to "kindle" (see ~/.ssh/config).
#
# Installs:
#   /mnt/us/dashboard/              kindle-dash (with PW5 fixes) + our local/ config
#   /mnt/us/extensions/kindle-dash/ KUAL menu entry
set -euo pipefail

HOST="${1:-kindle}"
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(dirname "$HERE")"
RELEASE="https://github.com/pascalw/kindle-dash/releases/download/v1.0.0-beta.4/kindle-dash-v1.0.0-beta.4.tgz"

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

# Binaries (xh, next-wakeup) come from the upstream release; scripts come from this repo.
curl -sSL -f "$RELEASE" | tar -xz -C "$STAGE" ./xh ./next-wakeup
mkdir -p "$STAGE/dashboard" "$STAGE/kual"
mv "$STAGE/xh" "$STAGE/next-wakeup" "$STAGE/dashboard/"
cp -r "$HERE/dashboard/." "$STAGE/dashboard/"
cp "$REPO/fonts/AtkinsonHyperlegible-Bold.ttf" "$STAGE/dashboard/"
cp -r "$HERE/kual/kindle-dash" "$STAGE/kual/"
chmod +x "$STAGE"/dashboard/*.sh "$STAGE"/dashboard/local/*.sh "$STAGE/dashboard/xh" "$STAGE/dashboard/next-wakeup"

echo "Copying to $HOST ..."
tar -C "$STAGE" -cf - dashboard kual | ssh "$HOST" '
  set -e
  mkdir -p /tmp/kd-install && cd /tmp/kd-install && tar -xf -
  mkdir -p /mnt/us/dashboard/logs /mnt/us/dashboard/local/state /mnt/us/extensions/kindle-dash
  cp -r dashboard/. /mnt/us/dashboard/
  cp -r kual/kindle-dash/. /mnt/us/extensions/kindle-dash/
  chmod +x /mnt/us/dashboard/*.sh /mnt/us/dashboard/local/*.sh /mnt/us/dashboard/xh /mnt/us/dashboard/next-wakeup
  cd / && rm -rf /tmp/kd-install
  ls -la /mnt/us/dashboard /mnt/us/dashboard/local /mnt/us/extensions/kindle-dash
'
echo "Done."
