#!/usr/bin/env bash
# Install Opensky (https://github.com/saadkamal/opensky) on Omarchy.
# x64 uses the release AppImage, which then keeps itself up to date. There is no
# ARM download, so there it is built from source; to update, change the three
# pinned values below. Its shortcuts are in hypr/bindings.lua.
set -eu

VERSION=0.9.10
COMMIT=507f4405883fc726b03998ecbee3a0716af8ca1d
APPIMAGE_SHA256=c04f01cf42c4b0f4abc35e8467f0a20ca6bcb698e0ff8ffd2f796434e86a059b

REPO=https://github.com/saadkamal/opensky
APP="$HOME/.local/opt/opensky"
BIN="$HOME/.local/bin/opensky"

# grim, wtype and XWayland come with Omarchy; wlrctl (clicks, scrolling) is in the AUR.
if ! command -v wlrctl >/dev/null; then
  if { : >/dev/tty; } 2>/dev/null; then
    omarchy pkg aur add wlrctl
  else
    echo "  todo  Opensky can't click or scroll yet. Run: omarchy pkg aur add wlrctl"
  fi
fi

install_appimage() {
  [ -x "$APP/Opensky.AppImage" ] && return
  mkdir -p "$APP"
  # No version in the name, so self-updates keep the same path.
  curl -fL --progress-bar -o "$APP/download" "$REPO/releases/download/v$VERSION/Opensky-$VERSION-linux-x64.AppImage"
  echo "$APPIMAGE_SHA256  $APP/download" | sha256sum --check --quiet
  chmod +x "$APP/download"
  mv "$APP/download" "$APP/Opensky.AppImage"
}

build_from_source() {
  [ "$(cat "$APP/.commit" 2>/dev/null)" = "$COMMIT" ] && return
  echo "  build Opensky $VERSION from source (takes a few minutes)"
  src="$(mktemp -d "${XDG_CACHE_HOME:-$HOME/.cache}/opensky-build.XXXXXX")"
  trap 'rm -rf "$src"' EXIT
  git -C "$src" init -q
  git -C "$src" fetch -q --depth 1 "$REPO.git" "$COMMIT"
  git -C "$src" checkout -q FETCH_HEAD
  (
    cd "$src"
    mise exec node@24 -- npm ci --ignore-scripts --no-audit --no-fund
    mise exec node@24 -- npx --no-install electron-builder --linux dir --publish never --config.directories.output=out
  )
  built="$(dirname "$(find "$src/out" -maxdepth 2 -type f -name opensky)")"
  echo "$COMMIT" > "$built/.commit"
  mkdir -p "$(dirname "$APP")"
  rm -rf "$APP"
  mv "$built" "$APP"
}

if [ "$(uname -m)" = x86_64 ]; then
  install_appimage
  target="$APP/Opensky.AppImage"
else
  build_from_source
  target="$APP/opensky"
fi

mkdir -p "$(dirname "$BIN")" "$HOME/.local/share/applications"
ln -sfn "$target" "$BIN"

ICON="$HOME/.local/share/icons/opensky.png"
if [ ! -f "$ICON" ]; then
  mkdir -p "$(dirname "$ICON")"
  curl -fsSL -o "$ICON" "https://raw.githubusercontent.com/saadkamal/opensky/$COMMIT/assets/icon.png"
fi
cat > "$HOME/.local/share/applications/opensky.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Opensky
Comment=Control your desktop by voice or text
Exec="$BIN"
Icon=$ICON
Terminal=false
DESKTOP
echo "  ok    Opensky"
