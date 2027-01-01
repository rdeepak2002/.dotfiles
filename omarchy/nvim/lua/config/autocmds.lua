-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

-- Show changes that other programs make to open files within a second. LazyVim only
-- checks when nvim gets focus. Files with unsaved edits are left alone.
vim.fn.timer_start(1000, function()
  if vim.api.nvim_get_mode().mode ~= "n" then
    return
  end
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    local bo = vim.bo[buf]
    if vim.api.nvim_buf_is_loaded(buf) and bo.buftype == "" and not bo.modified then
      if vim.uv.fs_stat(vim.api.nvim_buf_get_name(buf)) then
        vim.cmd("silent! checktime " .. buf)
      end
    end
  end
end, { ["repeat"] = -1 })
