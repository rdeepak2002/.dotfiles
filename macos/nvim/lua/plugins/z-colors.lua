return {
  {
    "Mofiqul/vscode.nvim",
    lazy = true,
    priority = 1000,
    opts = { transparent = true, italic_comments = true },
  },
  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = function()
        local mode = vim.fn.system({ "defaults", "read", "-g", "AppleInterfaceStyle" })
        vim.o.background = mode:match("Dark") and "dark" or "light"
        vim.cmd.colorscheme("vscode")
      end,
    },
  },
}
