#!/usr/bin/env bash
# Install Blender. Arch has a package for x86_64 only, so on ARM it runs from a
# Fedora container. "install.sh --update" gets the newest version.
set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
IMAGE=localhost/dotfiles-blender

add() {
  command -v "$1" >/dev/null 2>&1 && return
  if [ -t 0 ] || sudo -n true 2>/dev/null; then omarchy pkg add "$2"
  else echo "  skip  Blender needs sudo once: run ~/.dotfiles/omarchy/blender/install.sh in a terminal"; exit 0; fi
}

if [ "$(uname -m)" != aarch64 ]; then
  add blender blender
  echo "  ok    Blender"
  exit 0
fi

add podman podman
if [ "${1:-}" = --update ] || ! podman image exists "$IMAGE"; then
  echo "  ...   building Blender (about 3 GB, a few minutes)"
  podman build --quiet --pull=newer --no-cache -t "$IMAGE" "$HERE" >/dev/null
  podman image prune --force --filter "label=dotfiles=blender" >/dev/null
fi

mkdir -p "$HOME/.local/bin" "$HOME/.local/share/applications" "$HOME/.local/share/icons/hicolor/scalable/apps"
ln -sfn "$HERE/blender" "$HOME/.local/bin/blender"
ln -sfn "$HERE/blender.desktop" "$HOME/.local/share/applications/blender.desktop"
icon="$HOME/.local/share/icons/hicolor/scalable/apps/blender.svg"
[ -s "$icon" ] || podman run --rm "$IMAGE" cat /usr/share/icons/hicolor/scalable/apps/blender.svg > "$icon"
echo "  ok    Blender"
