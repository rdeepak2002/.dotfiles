-- Let Neovim use the native macOS clipboard provider.
vim.opt.clipboard:append("unnamedplus")
vim.g.autoformat = false
vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.title = true
vim.opt.titlestring = "nvim %{fnamemodify(getcwd(), ':~')}"
