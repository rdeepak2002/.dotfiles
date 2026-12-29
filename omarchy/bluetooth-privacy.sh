#!/usr/bin/env bash
# Keep Bluetooth LE privacy off on Apple Silicon. With it on, BlueFerry's advertising makes linux-aurora
# reuse freed memory about 15 minutes later, and the laptop resets without warning:
# https://github.com/omacom/linux-aurora/issues/644
# Omarchy turns it on for Xbox controllers, but leaves an explicit "off" alone.
# Remove this once the installed kernel has the fix (CVE-2026-143309).
# Needs sudo, so it is skipped when there is no terminal to ask in.
set -eu

CONF=/etc/bluetooth/main.conf
[ -f "$CONF" ] && pacman -Q linux-aurora >/dev/null 2>&1 || exit 0

if grep -qE '^Privacy *= *off' "$CONF"; then
  echo "  ok    Bluetooth privacy is off"
elif [ -t 0 ] || sudo -n true 2>/dev/null; then
  if grep -qE '^Privacy *=' "$CONF"; then
    sudo sed -i -E 's/^Privacy *=.*/Privacy = off/' "$CONF"
  else
    sudo sed -i -E '0,/^\[General\]/s//[General]\nPrivacy = off/' "$CONF"
  fi
  echo "  set   Bluetooth privacy off: restart the computer to apply it"
else
  echo "  skip  Bluetooth privacy needs sudo: run ~/.dotfiles/omarchy/bluetooth-privacy.sh in a terminal"
fi
