#!/usr/bin/env sh
DEBUG=${DEBUG:-false}
[ "$DEBUG" = true ] && set -x

DIR="$(dirname "$0")"
# Working files live in RAM (/tmp), not the Kindle's storage, so nothing is written to
# storage every refresh. Storage writes interrupted by a forced restart can trigger E3.
RUN_DIR=/tmp/kindle-dash
mkdir -p "$RUN_DIR"
DASH_PNG="$RUN_DIR/dash.png"
POWER_KEY=/dev/input/event0 # bd71828-pwrkey on the PW5
FETCH_DASHBOARD_CMD="$DIR/local/fetch-dashboard.sh"
LOW_BATTERY_CMD="$DIR/local/low-battery.sh"

REFRESH_SCHEDULE=${REFRESH_SCHEDULE:-"2,32 8-17 * * MON-FRI"}
FULL_DISPLAY_REFRESH_RATE=${FULL_DISPLAY_REFRESH_RATE:-0}
SLEEP_SCREEN_INTERVAL=${SLEEP_SCREEN_INTERVAL:-3600}
# PW5 (FW 5.19): the wake timer is the standard Linux RTC alarm, not mxc_rtc.0/wakeup_enable.
RTC=/sys/class/rtc/rtc0/wakealarm
AFTER_REFRESH_CMD="$DIR/local/after-refresh.sh"

LOW_BATTERY_REPORTING=${LOW_BATTERY_REPORTING:-false}
LOW_BATTERY_THRESHOLD_PERCENT=${LOW_BATTERY_THRESHOLD_PERCENT:-10}

# Start with a full refresh so nothing from the previous screen is left behind.
num_refresh=$FULL_DISPLAY_REFRESH_RATE

init() {
  if [ -z "$TIMEZONE" ] || [ -z "$REFRESH_SCHEDULE" ]; then
    echo "Missing required configuration."
    echo "Timezone: ${TIMEZONE:-(not set)}."
    echo "Schedule: ${REFRESH_SCHEDULE:-(not set)}."
    exit 1
  fi

  echo "Starting dashboard with $REFRESH_SCHEDULE refresh..."

  # PW5 (FW 5.19) has no /etc/init.d/framework; the reader UI is the upstart jobs below.
  initctl stop webreader >/dev/null 2>&1
  initctl stop framework >/dev/null 2>&1
  initctl stop lab126_gui >/dev/null 2>&1
  sleep 3
  cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor >"$RUN_DIR/governor" 2>/dev/null
  echo powersave >/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor
  lipc-set-prop com.lab126.powerd preventScreenSaver 1

  watch_power_button &
}

# A short press of the power button ends the dashboard cleanly and brings back the
# normal Kindle screen. (While the dashboard runs, the reader UI and its power menu
# are switched off, so this is the safe way out; no forced restart needed.)
watch_power_button() {
  # Block until the next power-key event (press or release).
  [ -c "$POWER_KEY" ] || return
  head -c 16 "$POWER_KEY" >/dev/null 2>&1
  echo "$(date) Power button pressed: stopping dashboard"
  /mnt/us/libkh/bin/fbink -q -m -M -t regular="$DIR/AtkinsonHyperlegible-Bold.ttf",px=64 "Closing dashboard..." 2>/dev/null
  "$DIR/stop.sh"
}

prepare_sleep() {
  echo "Preparing sleep"

  /usr/sbin/eips -f -g "$DIR/sleeping.png"

  # Give screen time to refresh
  sleep 2

  # Ensure a full screen refresh is triggered after wake from sleep
  num_refresh=$FULL_DISPLAY_REFRESH_RATE
}

refresh_dashboard() {
  echo "Refreshing dashboard"
  "$DIR/wait-for-wifi.sh" "$WIFI_TEST_IP"

  "$FETCH_DASHBOARD_CMD" "$DASH_PNG"
  fetch_status=$?

  if [ "$fetch_status" -ne 0 ]; then
    echo "Not updating screen, fetch-dashboard returned $fetch_status"
    return 1
  fi

  if [ "$num_refresh" -eq "$FULL_DISPLAY_REFRESH_RATE" ]; then
    num_refresh=0

    # trigger a full refresh once in every 4 refreshes, to keep the screen clean
    echo "Full screen refresh"
    /usr/sbin/eips -f -g "$DASH_PNG"
  else
    echo "Partial screen refresh"
    /usr/sbin/eips -g "$DASH_PNG"
  fi

  # Draw extras the PNG can't know about, e.g. the Kindle's battery level.
  [ -x "$AFTER_REFRESH_CMD" ] && "$AFTER_REFRESH_CMD"

  num_refresh=$((num_refresh + 1))
}

log_battery_stats() {
  battery_level=$(gasgauge-info -c)
  echo "$(date) Battery level: $battery_level."

  if [ "$LOW_BATTERY_REPORTING" = true ]; then
    battery_level_numeric=${battery_level%?}
    if [ "$battery_level_numeric" -le "$LOW_BATTERY_THRESHOLD_PERCENT" ]; then
      "$LOW_BATTERY_CMD" "$battery_level_numeric"
    fi
  fi
}

rtc_sleep() {
  duration=$1

  if [ "$DEBUG" = true ]; then
    sleep "$duration"
    return
  fi

  started=$(date +%s)
  echo 0 >"$RTC"
  echo "+$duration" >"$RTC"
  echo "mem" >/sys/power/state 2>/dev/null

  # If suspend was refused or ended early (e.g. a button press or USB event),
  # wait out the rest instead of looping straight into another refresh.
  elapsed=$(($(date +%s) - started))
  remaining=$((duration - elapsed))
  if [ "$remaining" -gt 5 ]; then
    echo "Suspend returned after ${elapsed}s; waiting ${remaining}s more"
    sleep "$remaining"
  fi
}

# REFRESH_SCHEDULE may hold several cron expressions separated by ";"
# (e.g. every 15 min all day, plus every 3 min at rush hour). Wake for whichever comes first.
next_wakeup() {
  best=""
  old_ifs=$IFS
  IFS=';'
  for sched in $REFRESH_SCHEDULE; do
    IFS=$old_ifs
    secs=$("$DIR/next-wakeup" --schedule="$sched" --timezone="$TIMEZONE") || continue
    if [ -z "$best" ] || [ "$secs" -lt "$best" ]; then best=$secs; fi
  done
  IFS=$old_ifs
  echo "${best:-900}"
}

main_loop() {
  while true; do
    log_battery_stats

    next_wakeup_secs=$(next_wakeup)

    if [ "$next_wakeup_secs" -gt "$SLEEP_SCREEN_INTERVAL" ]; then
      action="sleep"
      prepare_sleep
    else
      action="suspend"
      refresh_dashboard
    fi

    # take a bit of time before going to sleep, so this process can be aborted
    # (raise AWAKE_SECS in local/env.sh to leave more time for SSH)
    sleep "${AWAKE_SECS:-10}"

    echo "Going to $action, next wakeup in ${next_wakeup_secs}s"

    rtc_sleep "$next_wakeup_secs"
  done
}

init
main_loop
