# Apps and choices beyond a stock Omarchy. Sourced by install.sh.

# Installed with Omarchy's own commands, which skip what is already there.
CLIS="claude codex agy grok muse"
DEFAULT_AGENT=codex
CLAUDE_MODEL=claude-opus-5-6
WALLPAPER=amekoji/1-tree-tops.webp
THEME="$(cat "$DOTFILES/omarchy/theme")"
BLUEFERRY_SETTINGS="$(jq -cS . "$DOTFILES/omarchy/blueferry-settings.json")"

for cli in $CLIS; do
  omarchy install ai cli --check "$cli" || omarchy install ai cli "$cli" || echo "  FAIL  could not install $cli"
done
has gh || omarchy-pkg-add-curated github-cli || echo "  FAIL  could not install gh"
# cli_package <command> <package>
cli_package() {
  has "$1" && return
  if [ -t 0 ] || sudo -n true 2>/dev/null; then omarchy pkg add "$2" || echo "  FAIL  could not install $1"
  else echo "  skip  $1 needs sudo: run omarchy pkg add $2 in a terminal"; fi
}
cli_package gws googleworkspace-cli
cli_package aws aws-cli-v2
cli_package age age
cli_package ninja ninja  # CMake needs it to build C++ modules
cli_package clangd clang  # C++ autocomplete in Neovim

# No two-finger swipe for back and forward in Chrome and Chromium. The files are
# edited, not linked, because Omarchy adds flags for each machine's hardware.
for flags in "$HOME/.config/chrome-flags.conf" "$HOME/.config/chromium-flags.conf"; do
  [ -f "$flags" ] || continue
  sed -i --follow-symlinks 's/TouchpadOverscrollHistoryNavigation,//; s/,TouchpadOverscrollHistoryNavigation//' "$flags"
  grep -q '^--overscroll-history-navigation=' "$flags" || echo '--overscroll-history-navigation=0' >> "$flags"
done

# Extra themes from Git.
while read -r name url; do
  case "$name" in '#'*) continue ;; esac
  [ -n "$url" ] || continue
  [ -d "$HOME/.config/omarchy/themes/$name" ] || git clone --quiet "$url" "$HOME/.config/omarchy/themes/$name" </dev/null ||
    echo "  FAIL  could not install theme $name"
done < "$DOTFILES/omarchy/themes"

# Extra wallpapers, copied from Omarchy's built-in themes.
while read -r name file; do
  case "$name" in '#'*|'') continue ;; esac
  dest="$HOME/.config/omarchy/backgrounds/$name/${file##*/}"
  [ -f "$dest" ] && continue
  mkdir -p "${dest%/*}" && cp "/usr/share/omarchy/themes/${file%/*}/backgrounds/${file##*/}" "$dest" || echo "  FAIL  could not add wallpaper $file"
done < "$DOTFILES/omarchy/backgrounds"

# once <name> <value> <command...>: run the command when the value here is new,
# so that updates don't undo a different choice made on this machine.
APPLIED="$HOME/.local/state/dotfiles"
once() {
  name=$1 value=$2
  shift 2
  if [ "$(cat "$APPLIED/$name" 2>/dev/null)" = "$value" ]; then echo "  ok    $name"; return; fi
  if "$@"; then
    mkdir -p "$APPLIED"
    echo "$value" > "$APPLIED/$name"
    echo "  set   $name: $value"
  else
    echo "  FAIL  $name: $value"
  fi
}

set_theme() {
  [ "$(cat "$HOME/.local/state/omarchy/current/theme.name" 2>/dev/null)" = "$THEME" ] || omarchy theme set "$THEME"
}

set_default_agent() {
  [ "$(omarchy default agent)" = "$DEFAULT_AGENT" ] || omarchy default agent --select "$DEFAULT_AGENT"
}

set_claude_model() {
  settings="$HOME/.claude/settings.json"
  [ -s "$settings" ] || echo '{}' > "$settings"
  updated="$(jq --arg model "$CLAUDE_MODEL" '.model = $model' "$settings")" && printf '%s\n' "$updated" > "$settings"
}

# Merged in, not linked, because BlueFerry keeps the iPhone's address in the same file.
set_blueferry_settings() {
  settings="$HOME/.config/blueferry/settings.json"
  mkdir -p -m 700 "${settings%/*}"
  [ -s "$settings" ] || (umask 077 && echo '{}' > "$settings")
  updated="$(jq --argjson choices "$BLUEFERRY_SETTINGS" '. + $choices' "$settings")" || return
  [ "$updated" = "$(jq . "$settings")" ] && return
  printf '%s\n' "$updated" > "$settings"
  systemctl --user try-restart blueferry.service
}

once theme "$THEME" set_theme
once wallpaper "$WALLPAPER" omarchy theme bg set "$HOME/.config/omarchy/backgrounds/$WALLPAPER"
once window-glass glassy omarchy hyprland window transparency glassy
once bar-background opaque omarchy bar background opaque
once default-agent "$DEFAULT_AGENT" set_default_agent
once claude-model "$CLAUDE_MODEL" set_claude_model
once blueferry-settings "$BLUEFERRY_SETTINGS" set_blueferry_settings
# "probe" is the test program agents build to try out code. It crashes on purpose, so no pop-up for it.
# To undo: omarchy crash mute probe off
once crash-mute probe omarchy-crash-mute probe
# The same for my own programs while I work on them: "tests" and "snakelet".
once crash-mute-tests tests omarchy-crash-mute tests
once crash-mute-snakelet snakelet omarchy-crash-mute snakelet
