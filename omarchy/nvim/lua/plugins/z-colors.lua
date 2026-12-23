-- Neovim's colors, whatever the desktop theme is. Dark can be "darcula-dark"
-- (classic IntelliJ), "jb" (current IntelliJ) or "vscode". The light one is used
-- when the Omarchy theme is light. To follow the desktop theme again, set the
-- colorscheme line and the theme-hotreload line below aside.
local dark_scheme, light_scheme = "darcula-dark", "vscode"

local function apply()
  local light = false
  local colors = io.open(vim.fn.expand("~/.local/state/omarchy/current/theme/colors.toml"))
  if colors then
    light = colors:read("*a"):find('mode%s*=%s*"light"') ~= nil
    colors:close()
  end
  vim.o.background = light and "light" or "dark"
  vim.cmd.colorscheme(light and light_scheme or dark_scheme)
end

return {
  {
    "Mofiqul/vscode.nvim",
    lazy = true,
    priority = 1000,
    opts = { transparent = true, italic_comments = true },
    init = function()
      -- Sent when the desktop theme changes while Neovim is open.
      vim.api.nvim_create_autocmd("User", {
        pattern = "LazyReload",
        callback = function()
          vim.schedule(function()
            apply()
            vim.cmd.source(vim.fn.stdpath("config") .. "/plugin/after/transparency.lua")
          end)
        end,
      })
    end,
  },
  { "LazyVim/LazyVim", opts = { colorscheme = apply } },
  -- Omarchy's own hot reload would switch back to the desktop theme's colors.
  { name = "theme-hotreload", dir = vim.fn.stdpath("config"), enabled = false },
}
