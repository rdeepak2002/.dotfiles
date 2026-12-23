-- IntelliJ's colors, to choose with Space u C: "jb" is the current IntelliJ
-- look and "darcula-dark" the classic one.
return {
  { "nickkadutskyi/jb.nvim", lazy = true, priority = 1000, opts = { transparent = true } },
  {
    "xiantang/darcula-dark.nvim",
    lazy = true,
    priority = 1000,
    init = function()
      -- It has no see-through option, so clear its background when it's chosen.
      vim.api.nvim_create_autocmd("ColorScheme", {
        pattern = "darcula-dark",
        callback = function()
          vim.cmd.source(vim.fn.stdpath("config") .. "/plugin/after/transparency.lua")
        end,
      })
    end,
  },
}
