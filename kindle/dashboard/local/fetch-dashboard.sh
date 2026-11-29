#!/usr/bin/env sh
# Download the dashboard image to "$1".
# Tries kindle-dash's bundled xh first. If that fails (e.g. the known HTTPS/certificate
# problem on some Paperwhites), falls back to the Kindle's own curl.
# The ?t= query avoids getting an older copy from the GitHub Pages cache.
URL="https://sanji12-sys-tech.github.io/kindle-dashboard/dashboard.png?t=$(date +%s)"
DIR="$(dirname "$0")"
OUT="$1"
TMP="$OUT.tmp"

rm -f "$TMP"
if "$DIR/../xh" --check-status -d -q -o "$TMP" get "$URL" 2>/dev/null; then
  echo "Fetched with xh"
elif curl -sS -f -m 30 -o "$TMP" "$URL"; then
  echo "Fetched with curl (xh failed)"
else
  echo "Fetch failed"
  rm -f "$TMP"
  exit 1
fi

# Only replace the current image with a real PNG, so a bad download never blanks the screen.
if [ "$(head -c 4 "$TMP" | tail -c 3)" != "PNG" ]; then
  echo "Downloaded file is not a PNG"
  rm -f "$TMP"
  exit 1
fi
mv "$TMP" "$OUT"
