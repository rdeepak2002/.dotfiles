#!/bin/bash
# Codex starts tool servers with only a few environment variables, so take the
# ones the sandbox desktop needs from the logged-in session.
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
while IFS= read -r line; do
  case "$line" in
    WAYLAND_DISPLAY=*|HYPRLAND_INSTANCE_SIGNATURE=*|DISPLAY=*|DBUS_SESSION_BUS_ADDRESS=*|XDG_DATA_DIRS=*|XDG_DATA_HOME=*|XDG_CURRENT_DESKTOP=*|XDG_SESSION_TYPE=*)
      name="${line%%=*}"
      [ -n "${!name:-}" ] || export "$line" ;;
  esac
done < <(systemctl --user show-environment)
exec python3 "$HOME/.config/omarchy/plugins/io.github.enricofranke.omarchy-computer-use/bin/agentdesk" mcp
