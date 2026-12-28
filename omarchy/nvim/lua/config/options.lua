-- Options are automatically loaded before lazy.nvim startup.
require("config.remote_clipboard").setup()

vim.g.autoformat = false

-- The current line shows its real number, the others how far away they are.
vim.opt.number = true
vim.opt.relativenumber = true

-- Name the window "nvim <folder>". The Control+Left/Right shortcuts in
-- hypr/bindings.lua look for it, to leave those keys to Neovim.
vim.opt.title = true
vim.opt.titlestring = "nvim %{fnamemodify(getcwd(), ':~')}"
