#!/usr/bin/env sh
DEBUG=${DEBUG:-false}
[ "$DEBUG" = true ] && set -x

DIR="$(dirname "$0")"
ENV_FILE="$DIR/local/env.sh"
# Log in RAM, not storage (see dash.sh). It is cleared on restart.
LOG_FILE="/tmp/kindle-dash/dash.log"

mkdir -p "$(dirname "$LOG_FILE")"

# shellcheck disable=SC1090
[ -f "$ENV_FILE" ] && . "$ENV_FILE"

if pgrep -f "[d]ashboard/dash.sh" >/dev/null 2>&1; then
  echo "Dashboard is already running"
  exit 0
fi

if [ "$DEBUG" = true ]; then
  "$DIR/dash.sh"
else
  # Fully detach (new session, no terminal). KUAL runs inside the reader framework,
  # and dash.sh stops that framework; without setsid it would be killed along with it.
  setsid nohup "$DIR/dash.sh" >>"$LOG_FILE" 2>&1 </dev/null &
fi
