#!/usr/bin/env sh
# Draws the current time (from the Kindle's own clock) in the box right of the
# temperature: "6:52" with "pm" underneath, centred. Needs no Wi-Fi.
# clock.txt comes with each download (see src/index.js and CLOCK in src/render.js):
#   <box left> <box top> <box width> <box height> <time px> <am/pm px>
DIR="$(dirname "$0")/.."
FBINK=/mnt/us/libkh/bin/fbink
FONT="$DIR/AtkinsonHyperlegible-Bold.ttf"
FILE=${1:-/tmp/kindle-dash/clock.txt}
SCREEN_WIDTH=1236
TIME_DOWN=${CLOCK_TIME_DOWN:--8}   # time text top, relative to the box top
AMPM_DOWN=${CLOCK_AMPM_DOWN:-119}  # am/pm text top, below the box top

[ -x "$FBINK" ] || exit 0

box="890 262 286 206 104 52" # used if clock.txt is missing
[ -s "$FILE" ] && box=$(head -n 1 "$FILE")
set -- $box
x=$1; y=$2; w=$3; h=$4
# fbink draws about 0.8x the size the picture uses for the same number.
size=$(($5 * 5 / 4)); ampm_size=$(($6 * 5 / 4))
right=$((SCREEN_WIDTH - x - w))

time=$(date +%I:%M | sed 's/^0//')
ampm=$(date +%p | tr 'APM' 'apm')

"$FBINK" -q -b -k top="$y",left="$x",width="$w",height="$h"
"$FBINK" -q -b -O -m -t regular="$FONT",px="$size",top=$((y + TIME_DOWN)),left="$x",right="$right" "$time"
"$FBINK" -q -b -O -m -t regular="$FONT",px="$ampm_size",top=$((y + AMPM_DOWN)),left="$x",right="$right" "$ampm"
"$FBINK" -q -s top="$y",left="$x",width="$w",height="$h"
