# Omarchy-only setup. Sourced by ../install.sh, never run on macOS.

. "$DOTFILES/omarchy/settings.sh"
bash "$DOTFILES/omarchy/opensky.sh" || echo "  FAIL  could not install Opensky"
bash "$DOTFILES/omarchy/opensky-voice.sh" || echo "  FAIL  could not set up voice for Opensky"

# Computer use: gives agents their own desktop. The Omarchy plugin carries the
# bar widget and the MCP server Codex uses; Claude Code has its own plugin.
CU_REPO=enricofranke/omarchy-computer-use
CU_DIR="$HOME/.config/omarchy/plugins/io.github.enricofranke.omarchy-computer-use"

if [ ! -d "$CU_DIR" ]; then
  omarchy plugin add "https://github.com/$CU_REPO.git" --enable --yes ||
    echo "  FAIL  could not install the computer-use plugin"
fi
if [ -d "$CU_DIR" ]; then
  link "$CU_DIR/skills/computer-use" "$HOME/.codex/skills/computer-use"
fi
if has claude && ! grep -qs '"omarchy-computer-use@omarchy-computer-use"' "$HOME/.claude/plugins/installed_plugins.json"; then
  { claude plugin marketplace add "$CU_REPO" &&
    claude plugin install omarchy-computer-use@omarchy-computer-use; } ||
    echo "  FAIL  could not install the Claude Code computer-use plugin"
fi

# After the plugin, because enabling it writes to shell.json.
link "$DOTFILES/omarchy/hypr/input.lua" "$HOME/.config/hypr/input.lua"
link "$DOTFILES/omarchy/hypr/bindings.lua" "$HOME/.config/hypr/bindings.lua"
link "$DOTFILES/omarchy/shell/shell.json" "$HOME/.config/omarchy/shell.json"
if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
  hyprctl reload >/dev/null
fi
