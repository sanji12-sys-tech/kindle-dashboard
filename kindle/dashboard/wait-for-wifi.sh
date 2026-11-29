#!/usr/bin/env sh
# Wait for a working internet connection (up to 90 s), reconnecting Wi-Fi if needed.
# Normally the reader UI asks the connection manager (cmd) to reconnect after the
# Kindle wakes. The dashboard stops that UI, so after a deep sleep Wi-Fi stays on but
# never rejoins the network (cmState READY/PENDING). We make that request ourselves,
# escalating step by step:
#   at once  Wi-Fi on + ask cmd to connect (what the reader UI does)
#   20 s     scan for networks, then ask again
#   45 s     switch the Wi-Fi radio off and on, then ask again
test_ip=$1

if [ -z "$test_ip" ]; then
  echo "No test ip specified"
  exit 1
fi

online() {
  ping -c 1 -W 2 "$test_ip" >/dev/null 2>&1
}

wifi_state() {
  lipc-get-prop com.lab126.wifid cmState 2>/dev/null
}

ask_to_connect() {
  lipc-set-prop com.lab126.cmd wirelessEnable 1 >/dev/null 2>&1
  lipc-set-prop com.lab126.wifid enable 1 >/dev/null 2>&1
  lipc-set-prop com.lab126.cmd ensureConnection wifi >/dev/null 2>&1
}

started=$(date +%s)
step="already online"
stage=0
until online; do
  elapsed=$(($(date +%s) - started))
  if [ "$stage" -eq 0 ]; then
    stage=1
    step="connect request"
    ask_to_connect
  elif [ "$stage" -eq 1 ] && [ "$elapsed" -ge 20 ]; then
    stage=2
    echo "Still offline after ${elapsed}s ($(wifi_state)); scanning"
    step="scan + connect request"
    lipc-set-prop com.lab126.wifid scan "" >/dev/null 2>&1
    sleep 3
    ask_to_connect
  elif [ "$stage" -eq 2 ] && [ "$elapsed" -ge 45 ]; then
    stage=3
    echo "Still offline after ${elapsed}s ($(wifi_state)); restarting Wi-Fi radio"
    step="radio off/on"
    lipc-set-prop com.lab126.wifid enable 0 >/dev/null 2>&1
    sleep 3
    ask_to_connect
  elif [ "$elapsed" -ge 90 ]; then
    echo "Couldn't connect to Wi-Fi ($(wifi_state))"
    exit 1
  fi
  sleep 1
done
echo "Wi-Fi connected after $(($(date +%s) - started))s ($step)"
