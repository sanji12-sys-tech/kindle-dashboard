#!/usr/bin/env sh

# Export environment variables here
export WIFI_TEST_IP=${WIFI_TEST_IP:-1.1.1.1}
export TIMEZONE=${TIMEZONE:-"Australia/Sydney"}

# Several cron schedules, separated by ";". The Kindle wakes for whichever is next.
# Each wake is 2 min after a GitHub publish (see .github/workflows/day.yml), so the
# image is fresh:
#  1) Every 5 min from 6:02am to 10:57pm (GitHub publishes 6:00, 6:05, ... 22:55),
#     except during rush hour:
#  2) Rush hour: every 3 min from 7:02 to 8:32 (GitHub publishes 7:00, 7:03, ... 8:30).
# Overnight the screen shows the "sleeping" image and the Kindle stays suspended.
FIVE="2,7,12,17,22,27,32,37,42,47,52,57"
export REFRESH_SCHEDULE=${REFRESH_SCHEDULE:-"$FIVE 6,9-22 * * *;37,42,47,52,57 8 * * *;2,5,8,11,14,17,20,23,26,29,32,35,38,41,44,47,50,53,56,59 7 * * *;2,5,8,11,14,17,20,23,26,29,32 8 * * *"}

# Between downloads, also wake every minute from 6:00 to 22:59 just to redraw the
# clock and the "in X min" next to each train. No Wi-Fi is needed, so each wake is
# brief, but the battery still runs down faster than with downloads alone.
# Leave empty to turn this off.
export TICK_SCHEDULE=${TICK_SCHEDULE-"* 6-22 * * *"}

# Partial refreshes don't flash; every 4th refresh is a full one, to clear E-ink ghosting.
export FULL_DISPLAY_REFRESH_RATE=${FULL_DISPLAY_REFRESH_RATE:-4}

# If the next refresh is an hour or more away, show the sleeping screen instead.
export SLEEP_SCREEN_INTERVAL=3600

# Seconds to stay awake after each refresh (time to SSH in for maintenance).
export AWAKE_SECS=${AWAKE_SECS:-10}

export LOW_BATTERY_REPORTING=${LOW_BATTERY_REPORTING:-false}
export LOW_BATTERY_THRESHOLD_PERCENT=10
