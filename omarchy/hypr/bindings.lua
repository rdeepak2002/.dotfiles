-- Keep only your personal keybinding overrides here. Add new bindings with
-- o.bind or replace defaults with o.rebind.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable only the preinstalled app/webapp bindings, set this in the same
-- place in ~/.config/hypr/hyprland.lua:
--   omarchy_preinstalled_bindings = false

-- Add a new binding. xdg-terminal-exec opens the default terminal.
-- o.bind("SUPER + SHIFT + R", "SSH", "xdg-terminal-exec -e ssh your-server")

-- Change an existing binding. o.rebind takes the same arguments as o.bind.
-- This example replaces the default file manager with Flea.
-- o.rebind("SUPER + SHIFT + F", "File manager", { launch = "flea" })

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, { panel = "omarchy.emojis" })

-- Opensky, installed by ~/.dotfiles/omarchy/opensky.sh. From its
-- packaging/omarchy/opensky.lua, with the full path to the command.
local opensky = os.getenv("HOME") .. "/.local/bin/opensky"
o.bind("SUPER + ALT + O", "Open Opensky", opensky)
o.bind("SUPER + ALT + ESCAPE", "Stop Opensky", opensky .. " --stop")

hl.window_rule({
  name = "opensky-bar",
  match = { title = "^Opensky$" },
  float = true,
  pin = true,
  move = { "monitor_w * 0.5 - window_w * 0.5", 40 },
})
hl.window_rule({
  name = "opensky-annotations",
  match = { title = "^Opensky Overlay$" },
  float = true,
  no_focus = true,
  no_initial_focus = true,
  move = { 0, 0 },
  size = { "monitor_w", "monitor_h" },
})
