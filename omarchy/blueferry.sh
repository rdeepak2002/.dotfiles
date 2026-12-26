#!/usr/bin/env bash
# Install BlueFerry: iMessage and SMS from a paired iPhone over Bluetooth.
# It is not in the package repos, so a pinned release is downloaded and checked.
# Needs sudo, so it is skipped when there is no terminal to ask in.
# Pairing is done by hand afterwards, in the BlueFerry app.
set -eu

VERSION=0.9.1-1
URL="https://github.com/erikwb/blueferry/releases/download/v${VERSION%-*}"
SUMS="68bcb46049b610c1e20c7d73881a03a423ccb86edc1ce896330ff2a334294227  blueferry-backend-$VERSION-any.pkg.tar.zst
ac1059cda1c2890d72ba37f822355a2dc1c9bbbe34dc6c0595f8ea6c2efe0a87  blueferry-quickshell-$VERSION-any.pkg.tar.zst"

# Any installed version is kept, so a newer one is never downgraded.
if pacman -Q blueferry-backend blueferry-quickshell >/dev/null 2>&1; then
  echo "  ok    blueferry"
  exit
fi
if ! [ -t 0 ] && ! sudo -n true 2>/dev/null; then
  echo "  skip  BlueFerry needs sudo: run ~/.dotfiles/omarchy/blueferry.sh in a terminal"
  exit
fi

dir="$(mktemp -d)"
trap 'rm -rf "$dir"' EXIT
cd "$dir"
for package in backend quickshell; do
  curl -fsSLO "$URL/blueferry-$package-$VERSION-any.pkg.tar.zst"
done
echo "$SUMS" | sha256sum --check --quiet
sudo pacman -U --noconfirm ./*.pkg.tar.zst
echo "  set   blueferry $VERSION: open BlueFerry to pair an iPhone"
