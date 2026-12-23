-- Loaded at the very end of hyprland.lua, because Omarchy's glassy mode is
-- applied after the other personal files and would override these rules.

-- Browsers and web apps stay solid, so that pages are easy to read.
local solid = { opacity = "1.0 override 1.0 override" }
o.window({ tag = "chromium-based-browser" }, solid)
o.window({ tag = "firefox-based-browser" }, solid)
o.window("^(google-chrome.*|chrome-.*|chromium.*|brave.*)$", solid)
