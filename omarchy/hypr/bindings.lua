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

-- Move windows with vim keys too, as Super+Shift+arrows does.
o.bind("SUPER + SHIFT + H", "Swap window to the left", hl.dsp.window.swap({ direction = "l" }))
o.bind("SUPER + SHIFT + J", "Swap window down", hl.dsp.window.swap({ direction = "d" }))
o.bind("SUPER + SHIFT + K", "Swap window up", hl.dsp.window.swap({ direction = "u" }))
o.bind("SUPER + SHIFT + L", "Swap window to the right", hl.dsp.window.swap({ direction = "r" }))

-- No shortcut for the Hardware menu.
hl.unbind("SUPER + CTRL + H")

-- No shortcuts for window transparency, window gaps or square windows.
hl.unbind("SUPER + BACKSPACE")
hl.unbind("SUPER + SHIFT + BACKSPACE")
hl.unbind("SUPER + CTRL + BACKSPACE")

-- No shortcuts for monitor scaling, which are easy to hit by accident. The
-- monitor panel in the top bar still changes it.
local slash = require("default.hypr.keyboard").key("SLASH")
hl.unbind("SUPER + " .. slash)
hl.unbind("SUPER + ALT + " .. slash)

-- Every screenshot goes to ~/Documents/Screenshots and the clipboard.
hl.env("OMASNAP_SCREENSHOT_DIR", os.getenv("HOME") .. "/Documents/Screenshots")

-- Command+Shift+4 on the MacBook, like macOS. code:13 is the 4 key.
o.bind("CTRL + SHIFT + code:13", "Screenshot", "omarchy-capture-screenshot")

-- Lock with the screensaver playing on top. Super+Ctrl+L still locks without it.
-- The rule lets the screensaver, and nothing else, show above the lock screen.
o.bind("SUPER + ALT + ESCAPE", "Lock with screensaver", '"$HOME/.dotfiles/omarchy/lock-screensaver.sh"')
hl.layer_rule({ match = { namespace = "^org\\.omarchy\\.screensaver$" }, above_lock = 1 })

-- Edit by word with Option, like macOS: Option+Backspace deletes the previous
-- word, Option+Left/Right move by a word, and adding Shift selects. Most apps
-- use Control for these, and Alt+Left/Right would go back and forward in
-- Chrome's history. Terminals already understand Alt, so they get it unchanged.
-- Holding the keys repeats.
local function word_key(key, extra_mods)
  return function()
    local mods = "CTRL"
    local window = hl.get_active_window()
    for _, tag in ipairs(window and window.tags or {}) do
      if tag:gsub("%*$", "") == "terminal" then
        mods = "ALT"
      end
    end
    mods = mods .. (extra_mods or "")
    hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down" }))
    hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up" }))
  end
end
o.bind("ALT + BACKSPACE", "Delete previous word", word_key("BackSpace"), { repeating = true })
o.bind("ALT + LEFT", "Move back a word", word_key("Left"), { repeating = true })
o.bind("ALT + RIGHT", "Move forward a word", word_key("Right"), { repeating = true })
o.bind("ALT + SHIFT + LEFT", "Select back a word", word_key("Left", " SHIFT"), { repeating = true })
o.bind("ALT + SHIFT + RIGHT", "Select forward a word", word_key("Right", " SHIFT"), { repeating = true })

-- Control+Left/Right go to the start and end of the line, like Command on macOS,
-- and adding Shift selects. Option moves by word, above.
-- Neovim gets Control+Left/Right unchanged, since LazyVim resizes splits with them.
-- It is recognized by the window title set in nvim/lua/config/options.lua.
local function in_neovim()
  local window = hl.get_active_window()
  for _, tag in ipairs(window and window.tags or {}) do
    if tag:gsub("%*$", "") == "terminal" then
      return ((window.title or "") .. " "):find("^nvim ") ~= nil
    end
  end
  return false
end
local function line_key(key, mods)
  return function()
    hl.dispatch(hl.dsp.send_key_state({ mods = mods or "", key = key, state = "down" }))
    hl.dispatch(hl.dsp.send_key_state({ mods = mods or "", key = key, state = "up" }))
  end
end
local function line_or_resize_key(line, arrow)
  local move, resize = line_key(line), line_key(arrow, "CTRL")
  return function()
    if in_neovim() then
      resize()
    else
      move()
    end
  end
end
o.bind("CTRL + LEFT", "Move to the start of the line", line_or_resize_key("Home", "Left"), { repeating = true })
o.bind("CTRL + RIGHT", "Move to the end of the line", line_or_resize_key("End", "Right"), { repeating = true })
o.bind("CTRL + SHIFT + LEFT", "Select to the start of the line", line_key("Home", "SHIFT"))
o.bind("CTRL + SHIFT + RIGHT", "Select to the end of the line", line_key("End", "SHIFT"))
