-- Keep only your personal input overrides here. Uncommented settings below
-- replace Omarchy's defaults.

-- Keyboard layout and options.
-- See https://wiki.hypr.land/Configuring/Basics/Variables/#input
-- hl.config({
--   input = {
--     -- Use multiple keyboard layouts and switch between them with Left Alt + Right Alt.
--     kb_layout = "us,dk,eu",
--     kb_options = "omarchy:shift_caps_compose,grp:alts_toggle",
--
--     -- Use a specific keyboard variant if needed (e.g. intl for international keyboards).
--     kb_variant = "intl",
--
--     -- Change speed of keyboard repeat.
--     repeat_rate = 40,
--     repeat_delay = 250,
--
--     -- Start with numlock on by default.
--     numlock_by_default = true,
--
--     -- Increase sensitivity for mouse/trackpad (default: 0).
--     sensitivity = 0.35,
--
--     -- Turn off mouse acceleration (default: adaptive).
--     accel_profile = "flat",
--
--     touchpad = {
--       -- Use natural (inverse) scrolling.
--       natural_scroll = true,
--
--       -- Use two-finger clicks for right-click instead of lower-right corner.
--       clickfinger_behavior = true,
--
--       -- Control the speed of your scrolling.
--       scroll_factor = 0.4,
--
--       -- Enable the touchpad while typing.
--       disable_while_typing = false,
--
--       -- Left-click-and-drag with three fingers. Turn off Omarchy's
--       -- three-finger gestures with omarchy_default_gestures = false first.
--       drag_3fg = 1,
--
--       -- Make taps only click: a tap followed by a touch-and-move no longer
--       -- starts a drag or a text selection.
--       tap_and_drag = false,
--     },
--   },
-- })

-- Ignore the touchpad's three-finger tap. It is a middle click, which pastes
-- the last selected text in most apps. Limited to the touchpad, so a mouse's
-- middle button keeps working. Find your touchpad's name with: hyprctl devices
-- hl.bind("mouse:274", function() end, {
--   device = { inclusive = true, list = { "your-touchpad-name" } },
-- })

-- App-specific touchpad scroll speeds.
-- o.window("(Alacritty|kitty)", { scroll_touchpad = 1.5 })
-- o.window("foot", { scroll_touchpad = 2.0 })
-- o.window("com.mitchellh.ghostty", { scroll_touchpad = 0.2 })

-- Change one of Omarchy's touchpad gestures by unsetting it first, since
-- Hyprland rejects a second gesture on the same fingers and direction. This
-- makes a three-finger swipe move focus instead (helpful on scrolling layout).
-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Gestures/
-- hl.gesture({ fingers = 3, direction = "left", action = "unset" })
-- hl.gesture({ fingers = 3, direction = "right", action = "unset" })
-- hl.gesture({ fingers = 3, direction = "left", action = function() hl.dispatch(hl.dsp.focus({ direction = "l" })) end })
-- hl.gesture({ fingers = 3, direction = "right", action = function() hl.dispatch(hl.dsp.focus({ direction = "r" })) end })

-- Faster pointer, slower touchpad scrolling.
hl.config({
  input = {
    sensitivity = 0.35, -- -1.0 to 1.0 (default: 0)
    touchpad = {
      scroll_factor = 0.3, -- close to macOS at slow speeds (Omarchy default: 0.4)
      tap_to_click = false, -- only a real press clicks, not a light tap
    },
  },
})

-- The MX Vertical mouse moves faster than the trackpads. Its name depends on how
-- it is connected and ends in a number when that name is taken.
for _, name in ipairs({ "logitech-mx-vertical", "logitech-mx-vertical-1", "mx-vertical-advanced-ergonomic-mouse", "mx-vertical-advanced-ergonomic-mouse-1" }) do
  hl.device({ name = name, sensitivity = 1.0 }) -- -1.0 to 1.0, so this is the fastest
end

-- Swap Control and Command on the MacBook's own keyboard, so Command+C copies
-- as on macOS. Omarchy's Super shortcuts are then on the Control key. Other
-- keyboards are not affected.
hl.device({
  name = "apple-spi-keyboard",
  kb_options = "omarchy:shift_caps_compose,ctrl:swap_lwin_lctl,ctrl:swap_rwin_rctl",
})

-- Turn off Omarchy's gestures: switching workspaces (3 fingers left/right), the
-- quick console (3 up), the menu (3 down), moving windows between workspaces
-- (4 left/right) and full screen (4 down).
hl.gesture({ fingers = 3, direction = "left", action = "unset" })
hl.gesture({ fingers = 3, direction = "right", action = "unset" })
hl.gesture({ fingers = 3, direction = "up", action = "unset" })
hl.gesture({ fingers = 3, direction = "down", action = "unset" })
hl.gesture({ fingers = 4, direction = "left", action = "unset" })
hl.gesture({ fingers = 4, direction = "right", action = "unset" })
hl.gesture({ fingers = 4, direction = "down", action = "unset" })
