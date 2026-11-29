#!/usr/bin/env sh
# Redraws "in X min" next to each train, using departures.txt from the last download.
# Needs no Wi-Fi, so the Kindle can run it every minute and go straight back to sleep.
# Each line of the file (see src/index.js):
#   <departure, Unix seconds> <box left> <box top> <box width> <box height>
# Must match countdownText() in src/render.js.
DIR="$(dirname "$0")/.."
FBINK=/mnt/us/libkh/bin/fbink
FONT="$DIR/AtkinsonHyperlegible-Bold.ttf"
FILE=${1:-/tmp/kindle-dash/departures.txt}
SCREEN_WIDTH=1236
TEXT_DOWN=${COUNTDOWN_TEXT_DOWN:-7} # text top, below the box top
# fbink draws about 0.8x the size the picture uses for the same number, so 44 -> 55.
PX=55

[ -x "$FBINK" ] || exit 0
[ -s "$FILE" ] || exit 0

now=$(date +%s)
top=""; bottom=0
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
  # Wipe exactly this box (and nothing around it, e.g. "change at ..." just below),
  # then draw the text without a background. -b: draw now, refresh the screen once at the end.
  "$FBINK" -q -b -k top="$y",left="$x",width="$w",height="$h"
  "$FBINK" -q -b -O -t regular="$FONT",px="$PX",top=$((y + TEXT_DOWN)),left="$x",right=$((SCREEN_WIDTH - x - w)) "$label"
  if [ -z "$top" ] || [ "$y" -lt "$top" ]; then top=$y; fi
  if [ $((y + h)) -gt "$bottom" ]; then bottom=$((y + h)); fi
done <"$FILE"

# One partial refresh over all the rows (full width), so the screen doesn't flash.
[ -n "$top" ] && "$FBINK" -q -s top="$top",left=0,width="$SCREEN_WIDTH",height=$((bottom - top))
exit 0
