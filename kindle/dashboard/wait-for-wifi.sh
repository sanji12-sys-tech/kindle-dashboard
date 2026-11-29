#!/usr/bin/env sh
# Wait for a working internet connection (up to 90 s), switching Wi-Fi on if needed.
# With the reader UI stopped, nothing else asks the Kindle to reconnect, e.g. right
# after it wakes from sleep, so we nudge wifid ourselves.
test_ip=$1

if [ -z "$test_ip" ]; then
  echo "No test ip specified"
  exit 1
fi

online() {
  ping -c 1 -W 2 "$test_ip" >/dev/null 2>&1
}

tries=0
until online; do
  # Every 20 s, make sure Wi-Fi is switched on (this also turns off Airplane Mode).
  if [ $((tries % 20)) -eq 0 ]; then
    lipc-set-prop com.lab126.cmd wirelessEnable 1 >/dev/null 2>&1
    lipc-set-prop com.lab126.wifid enable 1 >/dev/null 2>&1
  fi
  tries=$((tries + 1))
  if [ "$tries" -ge 90 ]; then
    echo "Couldn't connect to Wi-Fi ($(lipc-get-prop com.lab126.wifid cmState 2>/dev/null))"
    exit 1
  fi
  sleep 1
done
echo "Wi-Fi connected"
