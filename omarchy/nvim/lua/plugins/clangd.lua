-- Autocomplete, errors and go-to-definition in C++ from clangd, including modules and `import std`.
-- LazyVim's clangd extra is turned on in lazyvim.json.

-- clangd reads how each file is compiled from build/compile_commands.json, which CMake writes with this on.
vim.env.CMAKE_EXPORT_COMPILE_COMMANDS = "ON"

return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      inlay_hints = { exclude = { "vue", "c", "cpp" } },
      servers = {
        clangd = {
          -- Mason has no clangd for Linux on ARM, so omarchy/settings.sh installs it there.
          mason = vim.uv.os_uname().sysname ~= "Linux",
          cmd = {
            "clangd",
            "--background-index",
            "--clang-tidy",
            "--completion-style=detailed",
            "--fallback-style=llvm",
            "--header-insertion=never", -- it would add #include lines, which modules don't need
            "--experimental-modules-support",
            "--compile-commands-dir=build", -- also needed to find the `std` module
          },
        },
      },
    },
  },
}
