-- No autocomplete in Markdown files or while typing a comment, so Enter always
-- starts a new line.
local function in_comment()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  row = row - 1
  local parser = vim.treesitter.get_parser(0, nil, { error = false })
  if not parser then
    return false
  end
  parser:parse({ row, row + 1 })
  -- The cursor sits just after what was typed, so look at the character before it.
  local node = vim.treesitter.get_node({ pos = { row, math.max(col - 1, 0) } })
  while node do
    if node:type():find("comment", 1, true) then
      return true
    end
    node = node:parent()
  end
  return false
end

return {
  {
    "saghen/blink.cmp",
    opts = {
      enabled = function()
        if vim.bo.filetype:find("^markdown") then
          return false
        end
        local ok, comment = pcall(in_comment)
        if not (ok and comment) then
          return true
        end
        -- Close a list that was already open or on its way.
        vim.schedule(function()
          local trigger = require("blink.cmp.completion.trigger")
          if trigger.context then
            trigger.hide()
          end
        end)
        return false
      end,
    },
  },
}
