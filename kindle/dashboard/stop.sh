#!/usr/bin/env sh
# Stop the dashboard and bring back the normal Kindle reading screen.
pkill -f "[d]ashboard/dash.sh"
lipc-set-prop com.lab126.powerd preventScreenSaver 0 2>/dev/null
initctl start lab126_gui >/dev/null 2>&1
initctl start framework >/dev/null 2>&1
echo "Dashboard stopped; reader UI starting"
