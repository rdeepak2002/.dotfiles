#!/usr/bin/env bash
# Keep the computer running with the lid closed, even on battery. No sudo needed.
#   keep-awake.sh on [30m|4h|forever]   default 4h
#   keep-awake.sh off | status
# It runs as a user service, so it outlives the agent or terminal that started it.
set -euo pipefail

UNIT=keep-awake.service
MIN_BATTERY=15
IDLE_FILE="$HOME/.local/state/omarchy/indicators/stay-awake"
OWNS_IDLE="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/keep-awake-owns-idle"
SELF="$(readlink -f "$0")"

battery_low() {
  local dir
  for dir in /sys/class/power_supply/*/; do
    [ "$(cat "$dir/type" 2>/dev/null)" = Battery ] || continue
    [ "$(cat "$dir/scope" 2>/dev/null)" = Device ] && continue # a mouse or trackpad
    [ "$(cat "$dir/status" 2>/dev/null)" = Discharging ] || continue
    [ "$(cat "$dir/capacity" 2>/dev/null || echo 100)" -le "$MIN_BATTERY" ] && return 0
  done
  return 1
}

is_on() { systemctl --user is-active --quiet "$UNIT"; }

status() {
  if is_on; then
    systemctl --user show "$UNIT" -p Description --value
  else
    echo "Keep awake is off: the laptop sleeps when closed on battery"
  fi
}

case "${1:-status}" in
  on)
    length="${2:-4h}"
    if [ "$length" = forever ]; then
      limit=infinity until="until turned off"
    elif [[ $length =~ ^[1-9][0-9]*[mh]$ ]]; then
      limit="${length/%m/min}"
      seconds=$((${length%[mh]} * 60))
      [[ $length == *h ]] && seconds=$((seconds * 60))
      until="until $(date -d "+$seconds seconds" '+%a %H:%M')"
    else
      echo "Give a time such as 30m or 4h, or forever" >&2
      exit 2
    fi
    if battery_low; then
      echo "Battery is at $MIN_BATTERY% or less: plug in first" >&2
      exit 1
    fi
    if is_on; then systemctl --user stop "$UNIT"; fi
    systemd-run --user --quiet --collect --unit="$UNIT" \
      --description="Keep awake is on $until, or until the battery reaches $MIN_BATTERY%" \
      --property=RuntimeMaxSec="$limit" --property=ExecStopPost="$SELF _cleanup" \
      systemd-inhibit --what=handle-lid-switch:idle --mode=block \
      --who="Keep awake" --why="Running with the lid closed" "$SELF" _hold
    sleep 0.5
    is_on || { echo "Could not start: see journalctl --user -u $UNIT" >&2; exit 1; }
    status
    ;;
  off)
    if is_on; then systemctl --user stop "$UNIT"; fi
    status
    ;;
  status) status ;;
  _hold)
    # Also stop Omarchy's idle lock and screensaver, unless the user already did.
    if [ ! -e "$IDLE_FILE" ]; then
      touch "$OWNS_IDLE"
      omarchy toggle idle stay-awake
    fi
    until battery_low; do sleep 60; done
    echo "Battery is low, so the laptop may sleep again"
    ;;
  _cleanup)
    if [ -e "$OWNS_IDLE" ]; then
      rm -f "$OWNS_IDLE"
      omarchy toggle idle allow-idle
    fi
    ;;
  *)
    echo "Usage: keep-awake.sh on [30m|4h|forever] | off | status" >&2
    exit 2
    ;;
esac
