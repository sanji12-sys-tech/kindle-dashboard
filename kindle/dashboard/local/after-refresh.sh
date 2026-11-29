#!/usr/bin/env sh
# Runs after each screen refresh: draws the clock and train countdown, then prints
# the Kindle's battery level in the top-right corner, which the image leaves empty for it.
DIR="$(dirname "$0")/.."
FBINK=/mnt/us/libkh/bin/fbink
FONT="$DIR/AtkinsonHyperlegible-Bold.ttf"

"$(dirname "$0")/tick.sh"

level=$(gasgauge-info -c 2>/dev/null)
[ -n "$level" ] || exit 0
[ -x "$FBINK" ] || exit 0

label="Battery"
grep -q -s '^Charging' /sys/class/power_supply/*/status && label="Charging"

"$FBINK" -q -m -t regular="$FONT",px=40,top=82,left=860,right=60 "$label $level"
