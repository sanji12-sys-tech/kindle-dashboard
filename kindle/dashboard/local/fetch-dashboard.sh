#!/usr/bin/env sh
# Download the dashboard image to "$1", and next to it the train times for the
# countdown (departures.txt) and the clock's position (clock.txt).
# Tries kindle-dash's bundled xh first. If that fails (e.g. the known HTTPS/certificate
# problem on some Paperwhites), falls back to the Kindle's own curl.
# The ?t= query avoids getting an older copy from the GitHub Pages cache.
BASE="https://sanji12-sys-tech.github.io/kindle-dashboard"
DIR="$(dirname "$0")"
OUT="$1"
TMP="$OUT.tmp"
DEPARTURES="$(dirname "$OUT")/departures.txt"

# get <file name on the site> <save to>
get() {
  url="$BASE/$1?t=$(date +%s)"
  if "$DIR/../xh" --check-status -d -q -o "$2" get "$url" 2>/dev/null; then
    echo "Fetched $1 with xh"
  elif curl -sS -f -m 30 -o "$2" "$url"; then
    echo "Fetched $1 with curl (xh failed)"
  else
    echo "Fetch of $1 failed"
    return 1
  fi
}

rm -f "$TMP"
if ! get dashboard.png "$TMP"; then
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

# The countdown file must match this image (its trains and their positions), so an
# old copy is never kept. Without it, the image's own "in X min" stays on screen.
rm -f "$DEPARTURES"
get departures.txt "$DEPARTURES.tmp" && mv "$DEPARTURES.tmp" "$DEPARTURES"
rm -f "$DEPARTURES.tmp"

# Where the clock goes. If this download fails, keep the last copy (clock.sh also
# has the position built in).
CLOCK="$(dirname "$OUT")/clock.txt"
get clock.txt "$CLOCK.tmp" && mv "$CLOCK.tmp" "$CLOCK"
rm -f "$CLOCK.tmp"
exit 0
