# Omarchy-only setup. Sourced by ../install.sh, never run on macOS.

export DOTFILES_INSTALLING=1
. "$DOTFILES/omarchy/settings.sh"

# Computer use: gives agents their own desktop. The Omarchy plugin carries a
# bar widget (not on my bar) and the MCP server Codex uses; Claude Code has its own plugin.
CU_REPO=enricofranke/omarchy-computer-use
CU_DIR="$HOME/.config/omarchy/plugins/io.github.enricofranke.omarchy-computer-use"

if [ ! -d "$CU_DIR" ]; then
  omarchy plugin add "https://github.com/$CU_REPO.git" --enable --yes ||
    echo "  FAIL  could not install the computer-use plugin"
fi
if [ -d "$CU_DIR" ]; then
  link "$CU_DIR/skills/computer-use" "$HOME/.codex/skills/computer-use"
  # Agents work on a hidden workspace, so their desktop doesn't pop up over my windows.
  "$CU_DIR/bin/agentdesk" config set start_hidden true >/dev/null ||
    echo "  FAIL  could not keep the agents' desktop hidden"
fi
if has claude && ! grep -qs '"omarchy-computer-use@omarchy-computer-use"' "$HOME/.claude/plugins/installed_plugins.json"; then
  { claude plugin marketplace add "$CU_REPO" &&
    claude plugin install omarchy-computer-use@omarchy-computer-use; } ||
    echo "  FAIL  could not install the Claude Code computer-use plugin"
fi

# BlueFerry's bar panel. The app itself is installed by blueferry.sh, below.
if [ ! -d "$HOME/.config/omarchy/plugins/io.github.erikwb.blueferry" ]; then
  omarchy plugin add https://github.com/erikwb/omarchy-blueferry.git --enable --yes ||
    echo "  FAIL  could not install the BlueFerry bar panel"
fi

# After the plugins, because enabling them writes to shell.json.
link "$DOTFILES/omarchy/hypr/input.lua" "$HOME/.config/hypr/input.lua"
mkdir -p "$HOME/Documents/Screenshots"
mkdir -p "$HOME/.config/uwsm/env.d"
link "$DOTFILES/omarchy/uwsm-screenshots.sh" "$HOME/.config/uwsm/env.d/50-screenshots.sh"
link "$DOTFILES/omarchy/hypr/monitors.lua" "$HOME/.config/hypr/monitors.lua"
link "$DOTFILES/omarchy/hypr/bindings.lua" "$HOME/.config/hypr/bindings.lua"
link "$DOTFILES/omarchy/hypr/looknfeel.lua" "$HOME/.config/hypr/looknfeel.lua"
link "$DOTFILES/omarchy/hypr/after-toggles.lua" "$HOME/.config/hypr/after-toggles.lua"
if [ -f "$HOME/.config/hypr/hyprland.lua" ] && ! grep -q '^require("hypr.after-toggles")' "$HOME/.config/hypr/hyprland.lua"; then
  printf '\n-- From ~/.dotfiles: rules that must come after the toggles.\nrequire("hypr.after-toggles")\n' >>"$HOME/.config/hypr/hyprland.lua"
fi
link "$DOTFILES/omarchy/dbus-services/org.freedesktop.impl.portal.desktop.hyprland.service" "$HOME/.local/share/dbus-1/services/org.freedesktop.impl.portal.desktop.hyprland.service"
link "$DOTFILES/omarchy/nvim" "$HOME/.config/nvim"
link "$DOTFILES/omarchy/menu.jsonc" "$HOME/.config/omarchy/extensions/omarchy-menu.jsonc"
link "$DOTFILES/omarchy/record-themes.sh" "$HOME/.config/omarchy/hooks/theme-set.d/50-dotfiles"
link "$DOTFILES/omarchy/shell/shell.json" "$HOME/.config/omarchy/shell.json"

# `ssh hermes`. Each machine has its own key, which the server must be told about once.
mkdir -p -m 700 "$HOME/.ssh"
link "$DOTFILES/omarchy/ssh/hermes.conf" "$HOME/.ssh/config.d/hermes.conf"
if ! grep -qs '^Include config.d/' "$HOME/.ssh/config"; then
  { echo 'Include config.d/*.conf'; cat "$HOME/.ssh/config" 2>/dev/null || true; } >"$HOME/.ssh/config.new"
  chmod 600 "$HOME/.ssh/config.new"
  mv "$HOME/.ssh/config.new" "$HOME/.ssh/config"
fi
if [ ! -f "$HOME/.ssh/hermes_ed25519" ]; then
  ssh-keygen -q -t ed25519 -N '' -C "$(uname -n)" -f "$HOME/.ssh/hermes_ed25519"
  echo "  todo  add ~/.ssh/hermes_ed25519.pub to ~/.ssh/authorized_keys on the Hermes server"
fi

# Reopen apps, layouts and agent sessions after a restart or crash.
link "$DOTFILES/omarchy/session-restore/session-restore.service" "$HOME/.config/systemd/user/session-restore.service"
link "$DOTFILES/omarchy/session-restore/browser.conf" "$HOME/.config/systemd/user/omarchy-browser-prewarm.service.d/session-restore.conf"
systemctl --user daemon-reload
once session-restore on systemctl --user enable --now --quiet session-restore.service

"$DOTFILES/omarchy/usb-wake.sh" || echo "  FAIL  could not turn on USB wake"
"$DOTFILES/omarchy/usb-boot.sh" || echo "  FAIL  could not turn on USB at the disk password prompt"
"$DOTFILES/omarchy/bluetooth-privacy.sh" || echo "  FAIL  could not turn off Bluetooth privacy"
"$DOTFILES/omarchy/blueferry.sh" || echo "  FAIL  could not install BlueFerry"
"$DOTFILES/omarchy/blender/install.sh" || echo "  FAIL  could not install Blender"
if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
  hyprctl reload >/dev/null
fi
