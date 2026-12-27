-- Scale, resolution and arrangement are set from the monitor panel in the top
-- bar, as are refresh rate and rotation, and saved for each monitor in
-- ~/.local/state/omarchy/monitors/settings. This file is for what the panel
-- doesn't cover, and it loads after Omarchy's defaults. A choice made in the
-- panel still wins for that monitor, unless the panel's choices are switched
-- off below.
--
-- See https://wiki.hypr.land/Configuring/Basics/Monitors/
-- List current monitors and supported resolutions with: hyprctl monitors all

-- Ignore the monitor panel's saved choices, so this file alone sets every
-- monitor, such as to keep the same setup in your dotfiles across machines.
-- The panel's changes then last only until Hyprland reloads. With the panel
-- off, match a monitor by its description rather than the port it's in:
-- hl.monitor({ output = "desc:Dell Inc. DELL U2723QE", mode = "preferred", position = "auto", scale = 1.5 })
-- omarchy_monitor_panel_settings = false

-- Scale every monitor without a choice of its own (Omarchy picks "auto").
-- hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1.6 })

-- GTK and XWayland scale, a whole number (Omarchy sets 2 until a scale is
-- chosen in the panel, then follows the lowest monitor scale).
-- hl.env("GDK_SCALE", "1")

-- Keep a monitor off, such as the phantom output an Apple 6K XDR can show.
-- hl.monitor({ output = "DP-3", disabled = true })

-- Run a mode the panel doesn't offer: a resolution below 1080p or of another
-- shape, a fast rate at a resolution other than the current one, or a scale
-- outside its presets.
-- hl.monitor({ output = "DP-2", mode = "2560x1440@144", position = "auto", scale = 1.5 })

-- 10-bit color.
-- hl.monitor({ output = "DP-2", mode = "preferred", position = "auto", scale = 1, bitdepth = 10 })

-- Variable refresh rate (0 = off, 1 = always, 2 = fullscreen only, 3 = fullscreen games/video).
-- hl.config({ misc = { vrr = 2 } })

-- Samsung Odyssey Neo G9 57" (32:9, 7680x2160). Its preferred mode can come out
-- as 16:9 4K, which it stretches, as on an M1 Pro's HDMI port. The widest mode is
-- always 32:9: 7680x2160 where the computer can send it, else 5120x1440.
-- Matched by name, so it works on any port.
hl.monitor({ output = "desc:Samsung Electric Company Odyssey G95NC", mode = "maxwidth", position = "auto", scale = "auto" })

-- The same for the port it is in. A scale chosen in the panel is applied to the
-- port, and without this it would bring back the preferred, stretched mode.
local function widest(monitor)
  if monitor and (monitor.description or ""):find("Odyssey G95NC", 1, true) then
    hl.monitor({ output = monitor.name, mode = "maxwidth", position = "auto", scale = "auto" })
  end
end
for _, monitor in ipairs(hl.get_monitors()) do
  widest(monitor)
end
hl.on("monitor.added", widest)

-- 14px text while that monitor is connected (Omarchy's default is 12px).
for _, event in ipairs({ "hyprland.start", "config.reloaded", "monitor.added", "monitor.removed" }) do
  hl.on(event, function()
    hl.exec_cmd('"$HOME/.dotfiles/omarchy/monitor-text-size.sh"')
  end)
end
