-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- Space r: save and run the current file in a split below. Press q to close it.
--
-- A project can set its own command in a file named .nvim-run in its root, e.g.
--   python3 -m pytest {file}
-- {file} is the current file, and the command runs from the project root.
-- Neovim asks before using a .nvim-run that is new or has changed.
local runners = { python = "python3 {file}", sh = "bash {file}", javascript = "node {file}", go = "go run {file}" }
local run_buf, run_win, code_win, last

local function run_command()
  local file = vim.api.nvim_buf_get_name(0)
  if vim.bo.buftype ~= "" or file == "" then
    return nil, "Open a file to run first"
  end
  local command, cwd = runners[vim.bo.filetype], vim.fn.getcwd()
  local config = vim.fs.find(".nvim-run", { upward = true, type = "file", path = vim.fs.dirname(file) })[1]
  if config then
    local text = vim.secure.read(config)
    if type(text) ~= "string" then
      return nil, "Not trusted: " .. config
    end
    command, cwd = nil, vim.fs.dirname(config)
    for line in vim.gsplit(text, "\n") do
      line = vim.trim(line)
      if line ~= "" and line:sub(1, 1) ~= "#" then
        command = line
        break
      end
    end
  end
  if not command then
    return nil, "No command to run this file. Add one to .nvim-run in the project root"
  end
  vim.cmd("silent update")
  local quoted = vim.fn.shellescape(file)
  return { command = command:gsub("{file}", function() return quoted end), cwd = cwd }
end

vim.keymap.set("n", "<leader>r", function()
  local in_output = run_buf ~= nil and vim.api.nvim_get_current_buf() == run_buf
  local run, problem = last, nil
  if not in_output then
    run, problem = run_command()
  end
  if not run then
    vim.notify(problem, vim.log.levels.WARN)
    return
  end
  last = run
  if not in_output then
    code_win = vim.api.nvim_get_current_win()
  end
  if run_buf and vim.api.nvim_buf_is_valid(run_buf) then
    vim.api.nvim_buf_delete(run_buf, { force = true })
  end
  vim.cmd("botright 15new")
  run_buf = vim.api.nvim_get_current_buf()
  local win = vim.api.nvim_get_current_win()
  run_win = win
  -- Closing the output goes back to the code, not to the file tree.
  vim.api.nvim_create_autocmd("WinClosed", {
    pattern = tostring(win),
    once = true,
    callback = function()
      if vim.api.nvim_get_current_win() ~= win then
        return
      end
      vim.schedule(function()
        if run_win == win and code_win and vim.api.nvim_win_is_valid(code_win) then
          vim.api.nvim_set_current_win(code_win)
        end
      end)
    end,
  })
  vim.fn.jobstart({ "bash", "-c", run.command }, { term = true, cwd = run.cwd })
  vim.keymap.set("n", "q", "<cmd>bdelete!<cr>", { buffer = run_buf, desc = "Close output" })
  vim.cmd("normal! G")
end, { desc = "Run file" })
