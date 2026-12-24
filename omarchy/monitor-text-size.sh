#!/usr/bin/env bash
# Bigger text while the Samsung Odyssey Neo G9 57" is connected, and the earlier
# size back once it is gone. Omarchy has one text size for all screens, so the
# laptop's own screen gets it too while both are on. Run by hypr/monitors.lua.
#
# It acts only when the monitor comes or goes, so a size picked by hand stays.
set -eu

MONITOR="Odyssey G95NC"
SIZE=14
state="$HOME/.local/state/dotfiles/monitor-text-size"  # exists while connected; holds the earlier size

mkdir -p "${state%/*}"
exec 9>"$state.lock"
flock 9
sleep "${SETTLE:-2}"  # a monitor waking up can drop out for a moment

monitors="$(hyprctl monitors -j | jq -r '.[] | select(.name != "FALLBACK") | .description')"
[ -n "$monitors" ] || exit 0  # every screen is off: nothing to decide yet
current="$(omarchy display text size | sed -n 's/^text size: \([0-9]*\).*/\1/p')"

if grep -qF "$MONITOR" <<<"$monitors"; then
  [ ! -e "$state" ] || exit 0
  [ "$current" = "$SIZE" ] || omarchy display text size "$SIZE" 9>&-
  if [ "$current" = "$SIZE" ]; then echo 12; else echo "$current"; fi > "$state"
elif [ -e "$state" ]; then
  [ "$current" != "$SIZE" ] || omarchy display text size "$(cat "$state")" 9>&-
  rm "$state"
fi
