#!/usr/bin/env sh
# Redraws "in X min" next to each train, using departures.txt from the last download.
# Needs no Wi-Fi, so the Kindle can run it every minute at rush hour and go straight
# back to sleep. Each line of the file (see src/index.js):
#   <departure, Unix seconds> <box left> <box top> <box width> <box height>
# Must match countdownText() in src/render.js.
DIR="$(dirname "$0")/.."
FBINK=/mnt/us/libkh/bin/fbink
FONT="$DIR/AtkinsonHyperlegible-Bold.ttf"
FILE=${1:-/tmp/kindle-dash/departures.txt}
SCREEN_WIDTH=1236

[ -x "$FBINK" ] || exit 0
[ -s "$FILE" ] || exit 0

now=$(date +%s)
while read -r departs x y w h; do
  [ -n "$h" ] || continue
  diff=$((departs - now))
  if [ "$diff" -lt 0 ]; then
    label="gone"
  elif [ "$diff" -lt 60 ]; then
    label="now"
  else
    label="in $((diff / 60)) min"
  fi
  # padding=BOTH fills the rest of the box with white, wiping the previous number.
  "$FBINK" -q -t regular="$FONT",px=44,top=$((y + 8)),left="$x",right=$((SCREEN_WIDTH - x - w)),padding=BOTH "$label"
done <"$FILE"
