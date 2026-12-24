#!/usr/bin/env bash
# Lock, with the screensaver playing on top of the lock screen. Any input closes
# the screensaver and leaves the lock screen. Bound to a key in hypr/bindings.lua,
# which also has the rule that lets the screensaver show above the lock.
set -u

MINUTES=10  # then the screensaver ends, and the lock turns the screen off

here="$(dirname "$(readlink -f "$0")")"

omarchy-system-lock

# The screensaver starts only once the session is really locked.
for _ in $(seq 50); do
  [ "$(omarchy-shell lock status | jq -r .secure)" = true ] && locked=1 && break
  sleep 0.1
done
[ -n "${locked:-}" ] || exit 1

omarchy-launch-screensaver force &
saver=$!
trap 'kill "$saver" 2>/dev/null' EXIT

timeout "${MINUTES}m" qs -p "$here/wait-for-input.qml" >/dev/null 2>&1 &
watcher=$!

# The lock turns the screen off after 5 seconds without input, and "wake" starts
# that countdown again. It answers "unlocked" after a fingerprint unlock.
while kill -0 "$saver" 2>/dev/null && kill -0 "$watcher" 2>/dev/null; do
  if [ $((tick=${tick:-0} + 1)) -ge 15 ]; then
    tick=0
    [ "$(omarchy-shell lock wake)" = ok ] || break
  fi
  sleep 0.2
done
kill "$watcher" 2>/dev/null
