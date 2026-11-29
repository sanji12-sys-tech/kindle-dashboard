#!/usr/bin/env sh
# Everything that changes every minute without a download: the clock and the
# "in X min" next to each train. Run after each download and on each TICK_SCHEDULE wake.
HERE="$(dirname "$0")"
"$HERE/clock.sh"
"$HERE/countdown.sh"
