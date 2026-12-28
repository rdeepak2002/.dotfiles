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

sudo=sudo
[ "$(id -u)" != 0 ] || sudo=

if cmp -s "$CONF" "$DEST"; then
  echo "  ok    $DEST"
elif [ -z "$sudo" ] || [ -t 0 ] || sudo -n true 2>/dev/null; then
  $sudo bash -s "$CONF" "$DEST" <<'ROOT'
set -u
# A Mac that starts with Limine boots a single .efi file that has the boot image
# inside it. "mkinitcpio -P" doesn't update that file, limine-mkinitcpio does.
limine=
if [ -f /var/lib/omarchy/limine.enabled ]; then
  limine=$(set +u; . /etc/default/limine; echo "$ESP_PATH/EFI/Linux")
  [ -d "$limine" ] || { echo "no boot files in $limine" >&2; exit 1; }
fi
images() {
  find /boot -maxdepth 1 -name 'initramfs-*.img'
  [ -z "$limine" ] || find "$limine" -maxdepth 1 -name '*.efi'
}
has_driver() {
  [ -n "$(images)" ] || return 1
  for image in $(images); do
    lsinitcpio "$image" | grep '/dwc3-apple\.ko' >/dev/null || { echo "no USB-C driver in $image" >&2; return 1; }
  done
}
rebuild() {
  /usr/bin/mkinitcpio -P && { [ -z "$limine" ] || limine-mkinitcpio; }
} </dev/null
[ ! -f "$2" ] || cp -p "$2" "$2.old"
install -m 644 "$1" "$2"
if rebuild && has_driver; then
  rm -f "$2.old" /boot/initramfs-*.img.before-usb
  sync
else
  # Without the setting, a rebuild gives the same boot image as before.
  rm -f "$2" "$2.old"
  rebuild
  sync
  echo "The USB-C driver could not be added, so the boot image is as it was." >&2
  exit 1
fi
ROOT
  echo "  set   $DEST"
else
  echo "  skip  USB at the disk password prompt needs sudo: run ~/.dotfiles/omarchy/usb-boot.sh in a terminal"
fi
