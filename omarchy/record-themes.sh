#!/usr/bin/env bash
# Runs whenever the theme changes (an Omarchy theme-set hook). Writes the
# current theme and any extra themes to the dotfiles, ready to commit.
set -eu

# While installing, the dotfiles decide, not this machine.
[ -z "${DOTFILES_INSTALLING:-}" ] || exit 0

here="$(dirname "$(readlink -f "$0")")"
theme="$(cat "$HOME/.local/state/omarchy/current/theme.name")"
[ "$theme" = "$(cat "$here/theme")" ] || echo "$theme" > "$here/theme"

updated="$(
  awk '/^#/ || NF < 2' "$here/themes"
  omarchy theme extras | while read -r path; do
    url="$(git -C "$path" remote get-url origin)" || continue
    # A web address with a login in it could hold a token, and the repo is public.
    case "$url" in http*://*@*) continue ;; esac
    echo "$(basename "$path") $url"
  done
)"
[ "$updated" = "$(cat "$here/themes")" ] || printf '%s\n' "$updated" > "$here/themes"
