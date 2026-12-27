#!/usr/bin/env bash
# Put the driver for an Apple Silicon Mac's USB-C ports in the boot image, so
# that a USB keyboard works at the disk password prompt. Needs sudo, so it is
# skipped when there is no terminal to ask in.
set -eu

CONF="$(cd "$(dirname "$0")" && pwd)/mkinitcpio/96-usb-ports.conf"
DEST=/etc/mkinitcpio.conf.d/96-usb-ports.conf

case "$(modinfo -F filename dwc3-apple 2>/dev/null)" in
  /*) ;;
  *) echo "  skip  USB at the disk password prompt: only for Apple Silicon"; exit 0 ;;
esac

if cmp -s "$CONF" "$DEST"; then
  echo "  ok    $DEST"
elif [ -t 0 ] || sudo -n true 2>/dev/null; then
  sudo bash -s "$CONF" "$DEST" <<'ROOT'
set -u
has_driver() {
  for image in /boot/initramfs-*.img; do
    lsinitcpio "$image" | grep '/dwc3-apple\.ko' >/dev/null || return 1
  done
}
for image in /boot/initramfs-*.img; do cp -p "$image" "$image.before-usb" || exit 1; done
install -m 644 "$1" "$2"
if mkinitcpio -P && has_driver; then
  sync
else
  for image in /boot/initramfs-*.img; do cp -p "$image.before-usb" "$image"; done
  rm -f "$2"
  sync
  echo "The boot image could not be rebuilt, so the earlier one is back." >&2
  exit 1
fi
ROOT
  echo "  set   $DEST"
else
  echo "  skip  USB at the disk password prompt needs sudo: run ~/.dotfiles/omarchy/usb-boot.sh in a terminal"
fi
