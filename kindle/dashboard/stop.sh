#!/usr/bin/env sh
# Stop the dashboard and bring back the normal Kindle reading screen.
# Runs on a power-button press (see dash.sh), from KUAL, or over SSH.
pkill -f "[d]ashboard/dash.sh"

# Undo what dash.sh changed: no pending RTC wake-up, normal CPU governor, normal screensaver.
echo 0 >/sys/class/rtc/rtc0/wakealarm 2>/dev/null
[ -f /tmp/kindle-dash/governor ] && cat /tmp/kindle-dash/governor >/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null
lipc-set-prop com.lab126.powerd preventScreenSaver 0 2>/dev/null

initctl start lab126_gui >/dev/null 2>&1
initctl start framework >/dev/null 2>&1
initctl start webreader >/dev/null 2>&1
echo "$(date) Dashboard stopped; reader UI starting"
