-- Format C++ files when saving, in projects that have a .clang-format file.
-- Elsewhere, Space c f still formats by hand.
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("clang_format_on_save", { clear = true }),
  pattern = "cpp",
  callback = function(args)
    if vim.fs.root(args.buf, ".clang-format") then
      vim.b[args.buf].autoformat = true
    end
  end,
})

return {
  { "mason-org/mason.nvim", opts = { ensure_installed = { "clang-format" } } },
  { "stevearc/conform.nvim", opts = { formatters_by_ft = { cpp = { "clang-format" } } } },
}
