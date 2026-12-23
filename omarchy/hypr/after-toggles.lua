-- Loaded at the very end of hyprland.lua, because Omarchy's glassy mode is
-- applied after the other personal files and would override these rules.

-- How solid glassy windows are: 1 is fully solid, and Omarchy's own is 0.75.
local glass = "0.85"
local toggle = io.open(os.getenv("HOME") .. "/.local/state/omarchy/toggles/hypr/window-glassy.lua")
if toggle then
  toggle:close()
  o.window(".*", { opacity = glass .. " " .. glass })
end

-- Websites are solid, so their colors show properly. Google search and new
-- tabs keep the glass look, told apart by the window title.
local browsers = "^(google-chrome.*|chrome-.*|chromium.*|brave.*|firefox.*)$"
local glassy_pages = "^(New Tab|.* - Google Search)( [-—] .*)?$"

o.window({ class = browsers }, { opacity = "1.0 override 1.0 override" })
o.window({ class = browsers, title = glassy_pages }, { opacity = glass .. " override " .. glass .. " override" })

-- Pictures and videos are solid too: Omarchy's viewer and screenshot editor.
o.window("^(omaview|omasnap.*|imv|mpv)$", { opacity = "1.0 override 1.0 override" })
