#!/usr/bin/env sh

# Export environment variables here
export WIFI_TEST_IP=${WIFI_TEST_IP:-1.1.1.1}
export TIMEZONE=${TIMEZONE:-"Australia/Sydney"}

# Refresh every 15 min from 6:05am to 10:50pm. Minutes 5/20/35/50 sit just after
# the GitHub build (which runs every 15 min from :00), so the image is fresh.
# Overnight the screen shows the "sleeping" image and the Kindle stays suspended.
export REFRESH_SCHEDULE=${REFRESH_SCHEDULE:-"5,20,35,50 6-22 * * *"}

# Partial refreshes don't flash; every 4th refresh is a full one, to clear E-ink ghosting.
export FULL_DISPLAY_REFRESH_RATE=${FULL_DISPLAY_REFRESH_RATE:-4}

# If the next refresh is an hour or more away, show the sleeping screen instead.
export SLEEP_SCREEN_INTERVAL=3600

# Seconds to stay awake after each refresh (time to SSH in for maintenance).
export AWAKE_SECS=${AWAKE_SECS:-10}

export LOW_BATTERY_REPORTING=${LOW_BATTERY_REPORTING:-false}
export LOW_BATTERY_THRESHOLD_PERCENT=10
