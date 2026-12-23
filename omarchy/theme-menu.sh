#!/usr/bin/env bash
# Omarchy's theme picker, with only the built-in themes listed in ./themes and
# any you have installed yourself. Opened from the menu, see menu.jsonc.
# With --list, prints those themes instead.
set -eu
shopt -s nullglob

here="$(dirname "$(readlink -f "$0")")"
user_themes="$HOME/.config/omarchy/themes"
stock_themes="${OMARCHY_PATH:-/usr/share/omarchy}/themes"

names="$({
  awk '!/^#/ && NF == 1 { print $1 }' "$here/themes"
  for path in "$user_themes"/*/; do basename "$path"; done
} | sort -u)"

if [ "${1:-}" = --list ]; then echo "$names"; exit; fi

previews="$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/theme-menu.XXXXXX")"
trap 'rm -rf "$previews"' EXIT
current="$(cat "$HOME/.local/state/omarchy/current/theme.name" 2>/dev/null || true)"
selected=""

for name in $names; do
  images=("$user_themes/$name"/preview.* "$stock_themes/$name"/preview.* "$user_themes/$name"/backgrounds/*)
  [ ${#images[@]} -gt 0 ] || continue
  link="$previews/$name.${images[0]##*.}"
  ln -s "${images[0]}" "$link"
  if [ "$name" = "$current" ]; then selected="$link"; fi
done

choice="$(omarchy-menu-images --print-name --show-labels --filterable --selected "$selected" "$previews")" || exit 0
if [ -n "$choice" ]; then omarchy theme set "$choice"; fi
