-- Avoid leaving a macOS file event handle open when Neo-tree exits.
return {
  "nvim-neo-tree/neo-tree.nvim",
  opts = { filesystem = { use_libuv_file_watcher = false } },
}
