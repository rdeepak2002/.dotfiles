-- Options are automatically loaded before lazy.nvim startup.
require("config.remote_clipboard").setup()

vim.g.autoformat = false

-- The current line shows its real number, the others how far away they are.
vim.opt.number = true
vim.opt.relativenumber = true
