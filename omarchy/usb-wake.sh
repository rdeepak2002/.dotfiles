#!/usr/bin/env bash
# Install the udev rule that lets USB hubs and keyboards wake the computer.
# Needs sudo, so it is skipped when there is no terminal to ask in.
set -eu

RULE="$(cd "$(dirname "$0")" && pwd)/udev/90-usb-wake.rules"
DEST=/etc/udev/rules.d/90-usb-wake.rules

if cmp -s "$RULE" "$DEST"; then
  echo "  ok    $DEST"
elif [ -t 0 ] || sudo -n true 2>/dev/null; then
  sudo install -m 644 "$RULE" "$DEST"
  sudo udevadm control --reload
  sudo udevadm trigger --subsystem-match=usb --action=change
  echo "  set   $DEST"
else
  echo "  skip  USB wake needs sudo: run ~/.dotfiles/omarchy/usb-wake.sh in a terminal"
fi
