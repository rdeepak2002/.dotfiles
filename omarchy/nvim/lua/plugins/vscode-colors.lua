-- Always use VS Code's default colors, whatever the desktop theme is: the dark
-- ones, or the light ones when the Omarchy theme is light. To follow the
-- desktop theme again, delete this file.
local function apply()
  local light = false
  local colors = io.open(vim.fn.expand("~/.local/state/omarchy/current/theme/colors.toml"))
  if colors then
    light = colors:read("*a"):find('mode%s*=%s*"light"') ~= nil
    colors:close()
  end
  vim.o.background = light and "light" or "dark"
  vim.cmd.colorscheme("vscode")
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
