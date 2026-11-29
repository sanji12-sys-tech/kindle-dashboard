#!/usr/bin/env sh

# Export environment variables here
export WIFI_TEST_IP=${WIFI_TEST_IP:-1.1.1.1}
export TIMEZONE=${TIMEZONE:-"Australia/Sydney"}

# Several cron schedules, separated by ";". The Kindle wakes for whichever is next.
#  1) Every 15 min from 6:05am to 10:50pm. Minutes 5/20/35/50 sit just after the
#     GitHub build (every 15 min from :00), so the image is fresh.
#  2) Rush hour: every 3 min from 7:02 to 8:32, 2 min after each rush-hour publish
#     (GitHub publishes at 7:00, 7:03, ... 8:30; see .github/workflows/rush.yml).
# Overnight the screen shows the "sleeping" image and the Kindle stays suspended.
export REFRESH_SCHEDULE=${REFRESH_SCHEDULE:-"5,20,35,50 6-22 * * *;2,5,8,11,14,17,20,23,26,29,32,35,38,41,44,47,50,53,56,59 7 * * *;2,5,8,11,14,17,20,23,26,29,32 8 * * *"}

# Partial refreshes don't flash; every 4th refresh is a full one, to clear E-ink ghosting.
export FULL_DISPLAY_REFRESH_RATE=${FULL_DISPLAY_REFRESH_RATE:-4}

# If the next refresh is an hour or more away, show the sleeping screen instead.
export SLEEP_SCREEN_INTERVAL=3600

# Seconds to stay awake after each refresh (time to SSH in for maintenance).
export AWAKE_SECS=${AWAKE_SECS:-10}

export LOW_BATTERY_REPORTING=${LOW_BATTERY_REPORTING:-false}
export LOW_BATTERY_THRESHOLD_PERCENT=10
