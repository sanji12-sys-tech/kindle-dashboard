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
TICK_CMD="$DIR/local/tick.sh"
TICK_SCHEDULE=${TICK_SCHEDULE:-""}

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

  # Something on screen straight away, rather than a blank screen while Wi-Fi connects.
  show_message "Starting dashboard..." "Connecting to Wi-Fi"
}

FBINK=/mnt/us/libkh/bin/fbink
FONT="$DIR/AtkinsonHyperlegible-Bold.ttf"
shown_dashboard=false

# Full-screen message: big title, smaller second line, and how to exit.
show_message() {
  [ -x "$FBINK" ] || return
  "$FBINK" -q -c -f -m -t regular="$FONT",px=72,top=560,left=60,right=60 "$1"
  [ -n "$2" ] && "$FBINK" -q -m -t regular="$FONT",px=44,top=700,left=60,right=60 "$2"
  "$FBINK" -q -m -t regular="$FONT",px=36,top=1450,left=60,right=60 "Press the power button to exit."
}

# 12-hour clock time for an epoch, e.g. "4:35 pm".
clock_at() {
  date -d "@$1" "+%I:%M %p" 2>/dev/null | sed -e 's/^0//' | tr 'APM' 'apm'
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
    retry_at=$(clock_at $(($(date +%s) + next_wakeup_secs)))
    if [ "$shown_dashboard" = true ]; then
      # Keep the last dashboard, with a small note along the bottom edge.
      [ -x "$FBINK" ] && "$FBINK" -q -m -t regular="$FONT",px=32,top=1600,left=60,right=60 "Offline since $(clock_at "$last_ok") - retrying at $retry_at"
    else
      show_message "No internet connection" "Trying again at $retry_at"
    fi
    return 1
  fi
  shown_dashboard=true
  last_ok=$(date +%s)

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
  tries=0
  while true; do
    remaining=$((duration - ($(date +%s) - started)))
    [ "$remaining" -gt 5 ] || break
    echo 0 >"$RTC"
    echo "+$remaining" >"$RTC"
    asked=$(date +%s)
    echo "mem" >/sys/power/state 2>/dev/null
    # Back (almost) at once means the suspend was refused, which happens when asked
    # again right after waking. Try again shortly, a few times.
    if [ $(($(date +%s) - asked)) -le 2 ] && [ "$tries" -lt 3 ]; then
      tries=$((tries + 1))
      echo "Suspend refused; retrying ($tries)"
      sleep 2
      continue
    fi
    break
  done

  # If suspend still didn't happen or ended early (e.g. a button press or USB event),
  # wait out the rest instead of looping straight into another refresh.
  elapsed=$(($(date +%s) - started))
  remaining=$((duration - elapsed))
  if [ "$remaining" -gt 5 ]; then
    echo "Suspend returned after ${elapsed}s; waiting ${remaining}s more"
    sleep "$remaining"
  fi
}

# Seconds until the next time in "$1": several cron expressions separated by ";"
# (e.g. every 5 min all day, plus every 3 min at rush hour); whichever comes first.
# Prints nothing if "$1" is empty.
next_wakeup() {
  best=""
  old_ifs=$IFS
  IFS=';'
  for sched in $1; do
    IFS=$old_ifs
    [ -n "$sched" ] || continue
    secs=$("$DIR/next-wakeup" --schedule="$sched" --timezone="$TIMEZONE") || continue
    if [ -z "$best" ] || [ "$secs" -lt "$best" ]; then best=$secs; fi
  done
  IFS=$old_ifs
  echo "$best"
}

next_refresh() {
  secs=$(next_wakeup "$REFRESH_SCHEDULE")
  echo "${secs:-900}"
}

# Between two downloads, wake for each TICK_SCHEDULE time just to redraw the clock and
# the "in X min" times. No Wi-Fi is needed, so each of these wakes takes only a moment.
# (Not logged each minute, to keep the log readable; rtc_sleep logs any problems.)
minute_ticks() {
  while true; do
    refresh_in=$(next_refresh)
    tick_in=$(next_wakeup "$TICK_SCHEDULE")
    # Stop when the next download comes first (it redraws these anyway).
    if [ -z "$tick_in" ] || [ "$tick_in" -ge $((refresh_in - 20)) ]; then return; fi
    rtc_sleep "$tick_in"
    "$TICK_CMD"
  done
}

main_loop() {
  while true; do
    log_battery_stats

    next_wakeup_secs=$(next_refresh)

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

    [ "$action" = suspend ] && minute_ticks

    # Worked out now, not before the refresh, so time spent waiting for Wi-Fi
    # doesn't make the next wake late.
    next_wakeup_secs=$(next_refresh)
    echo "Going to $action, next wakeup in ${next_wakeup_secs}s"

    rtc_sleep "$next_wakeup_secs"
  done
}

init
main_loop
