-- Keeps a record of the files, splits, tabs and file tree open in this Neovim,
-- so that ~/.dotfiles/omarchy/session-restore can bring them back after a
-- restart or crash. It starts `nvim -S <record>`, and then this also brings back
-- unsaved edits from the swap files.
local folder = (vim.env.XDG_STATE_HOME or (vim.env.HOME .. "/.local/state")) .. "/session-restore/nvim"

local group = vim.api.nvim_create_augroup("session_restore", { clear = true })

local function read(path)
  local file = io.open(path)
  local text = file and file:read("*a") or ""
  if file then
    file:close()
  end
  return text
end

-- The name says which process it belongs to: session-restore.py looks for it.
local boot = read("/proc/sys/kernel/random/boot_id"):sub(1, 8)
if boot == "" then
  return
end
local fields = vim.split(read("/proc/self/stat"):match(".*%)%s*(.*)"), "%s+")
local record = ("%s/%s-%d-%s.vim"):format(folder, boot, vim.uv.os_getpid(), fields[20])

local restored = false
for i, word in ipairs(vim.v.argv) do
  if word == "-S" and vim.startswith(vim.v.argv[i + 1] or "", folder .. "/") then
    restored = true
  end
end

-- The windows of a tab, without floating ones, in order.
local function windows_of(tab)
  return vim.tbl_filter(function(window)
    return vim.api.nvim_win_get_config(window).relative == ""
  end, vim.api.nvim_tabpage_list_wins(tab))
end

local function has_tree()
  for _, window in ipairs(windows_of(0)) do
    if vim.bo[vim.api.nvim_win_get_buf(window)].filetype == "neo-tree" then
      return true
    end
  end
  return false
end

local function has_files()
  for _, buffer in ipairs(vim.api.nvim_list_bufs()) do
    if vim.bo[buffer].buflisted and vim.bo[buffer].buftype == "" and vim.api.nvim_buf_get_name(buffer) ~= "" then
      return true
    end
  end
  return false
end

-- Saving

local last

local function save()
  if vim.fn.getcmdwintype() ~= "" or vim.api.nvim_get_mode().blocking then
    return
  end
  local tree = has_tree()
  if not (tree or restored or has_files()) then
    return
  end
  local draft = vim.fn.tempname()
  local session = vim.v.this_session
  local ok = pcall(vim.cmd, "silent noautocmd mksession! " .. vim.fn.fnameescape(draft))
  vim.v.this_session = session
  local text = read(draft)
  os.remove(draft)
  if not ok or text == "" then
    return
  end
  -- A folder that Neovim was started with is what the file tree shows.
  text = text:gsub("\n%$argadd ([^\n]*)", function(name)
    return vim.fn.isdirectory(vim.fn.expand(name)) == 1 and "" or nil
  end)
  -- The session file leaves out the file tree, so it has the wrong sizes.
  local view = { tree = tree, columns = vim.o.columns, lines = vim.o.lines, tabs = {} }
  for i, tab in ipairs(vim.api.nvim_list_tabpages()) do
    view.tabs[i] = vim.tbl_map(function(window)
      return { vim.api.nvim_win_get_width(window), vim.api.nvim_win_get_height(window) }
    end, windows_of(tab))
  end
  text = text .. ("let g:session_restore_view = '%s'\n"):format(vim.json.encode(view))
  if text == last then
    return
  end
  last = text
  -- Replaced in one step, so that a crash can't leave half of it.
  vim.fn.mkdir(folder, "p", tonumber("700", 8))
  vim.uv.fs_open(record .. ".new", "w", tonumber("600", 8), function(_, file)
    if not file then
      return
    end
    vim.uv.fs_write(file, text, 0, function(failed)
      vim.uv.fs_fsync(file, function()
        vim.uv.fs_close(file, function()
          if not failed then
            vim.uv.fs_rename(record .. ".new", record, function() end)
          end
        end)
      end)
    end)
  end)
end

local waiting = false

local function save_soon()
  if waiting then
    return
  end
  waiting = true
  vim.defer_fn(function()
    waiting = false
    save()
  end, 2000)
end

-- Restoring

-- Swap files that a crash left behind, newest first. Neovim itself deals with
-- those of a Neovim that is still running.
local function left_behind()
  local found = {}
  local swaps = vim.fn.stdpath("state") .. "/swap" -- swapfilelist() gives broken paths
  for file in vim.fs.dir(swaps) do
    local swap = swaps .. "/" .. file
    local info = file:match("%.sw%a$") and vim.fn.swapinfo(swap) or { error = true }
    if not info.error and info.dirty == 1 and (info.pid or 0) == 0 then
      local name = vim.fn.fnamemodify(vim.fn.expand(info.fname), ":p")
      table.insert(found, { path = swap, file = name, mtime = info.mtime })
    end
  end
  table.sort(found, function(a, b)
    return vim.fn.getftime(a.path) > vim.fn.getftime(b.path)
  end)
  return found
end

-- Open files without asking about those: `recover` looks at them afterwards.
local function on_swap()
  local info = vim.fn.swapinfo(vim.v.swapname)
  if vim.v.swapchoice == "" and not info.error and (info.pid or 0) == 0 then
    vim.v.swapchoice = info.dirty == 1 and "e" or "d"
  end
end

-- Replace only the lines that differ, so that the cursor and folds stay put.
local function change(buffer, old, new)
  local first, last_old, last_new = 1, #old, #new
  while first <= last_old and first <= last_new and old[first] == new[first] do
    first = first + 1
  end
  while last_old >= first and last_new >= first and old[last_old] == new[last_new] do
    last_old, last_new = last_old - 1, last_new - 1
  end
  vim.api.nvim_buf_set_lines(buffer, first - 1, last_old, false, vim.list_slice(new, first, last_new))
end

-- Put unsaved text back as an edit that can be undone or saved. If the file or
-- buffer has changed since, keep the text in a file of its own instead.
local function recover(buffer, swap)
  local name = vim.fn.fnamemodify(swap.file, ":~:.")
  local draft = vim.fn.tempname()
  -- :recover asks questions, so another Neovim reads the swap file.
  vim.system({
    vim.v.progpath, "-u", "NONE", "-i", "NONE", "-n", "--headless", "-r", swap.path,
    "+set fileformat=unix fileencoding=utf-8", "+silent write! " .. vim.fn.fnameescape(draft), "+qa!",
  }):wait(10000)
  if vim.fn.filereadable(draft) == 0 then
    vim.notify(("Could not read the unsaved edits in %s. They are still in %s"):format(name, swap.path),
      vim.log.levels.WARN)
    return
  end
  local shortmess = vim.o.shortmess
  vim.o.shortmess = shortmess .. "A" -- bufload() would stop to say that there is a swap file
  vim.fn.bufload(buffer)
  vim.o.shortmess = shortmess
  local old, new = vim.api.nvim_buf_get_lines(buffer, 0, -1, false), vim.fn.readfile(draft)
  local same = vim.deep_equal(old, new)
  if not same and vim.bo[buffer].modifiable and not vim.bo[buffer].modified
    and vim.fn.getftime(swap.file) == swap.mtime then
    -- The record has the cursors as they were with these edits.
    local cursors = {}
    for _, window in ipairs(vim.fn.win_findbuf(buffer)) do
      cursors[window] = vim.api.nvim_win_get_cursor(window)
    end
    change(buffer, old, new)
    for window, cursor in pairs(cursors) do
      pcall(vim.api.nvim_win_set_cursor, window, cursor)
    end
    vim.api.nvim_buf_call(buffer, function()
      vim.cmd("silent! preserve")
    end)
    vim.notify("Brought back unsaved edits in " .. name)
  elseif not same then
    local copy = ("%s/recovered/%s-%s"):format(folder, os.date("%Y%m%d-%H%M%S"), vim.fs.basename(swap.file))
    vim.fn.mkdir(vim.fs.dirname(copy), "p", tonumber("700", 8))
    if vim.fn.writefile(new, copy) ~= 0 then
      return
    end
    vim.notify(("%s has changed since your unsaved edits, which are in %s"):format(name, copy), vim.log.levels.WARN)
  end
  os.remove(draft)
  os.remove(swap.path)
end

local function recover_all()
  local buffers = {}
  for _, buffer in ipairs(vim.api.nvim_list_bufs()) do
    if vim.bo[buffer].buflisted and vim.bo[buffer].buftype == "" then
      buffers[vim.api.nvim_buf_get_name(buffer)] = buffer
    end
  end
  for _, swap in ipairs(left_behind()) do
    if buffers[swap.file] then
      recover(buffers[swap.file], swap)
    end
  end
end

local function resize(view)
  for i, tab in ipairs(vim.api.nvim_list_tabpages()) do
    local windows, sizes = windows_of(tab), view.tabs[i] or {}
    if #windows > 1 and #windows == #sizes then
      for _ = 1, 2 do -- each one also moves its neighbours
        for j, window in ipairs(windows) do
          vim.api.nvim_win_set_width(window, math.floor(sizes[j][1] * vim.o.columns / view.columns + 0.5))
          vim.api.nvim_win_set_height(window, math.floor(sizes[j][2] * vim.o.lines / view.lines + 0.5))
        end
      end
    end
  end
end

local function restore_view()
  local ok, view = pcall(vim.json.decode, vim.g.session_restore_view or "")
  if not ok then
    return
  end
  if view.tree and not has_tree() then
    pcall(vim.cmd, "Neotree show")
  end
  -- The terminal gets its final size a little later, and LazyVim then makes all
  -- splits equal.
  local started = vim.uv.now()
  local fit = vim.schedule_wrap(function()
    pcall(resize, view)
  end)
  vim.defer_fn(fit, 300)
  vim.api.nvim_create_autocmd("VimResized", {
    group = group,
    callback = function()
      if vim.uv.now() - started > 60000 then
        return true
      end
      fit()
    end,
  })
end

local swaps = restored and vim.api.nvim_create_autocmd("SwapExists", { group = group, callback = on_swap })

vim.api.nvim_create_autocmd("UIEnter", {
  group = group,
  once = true,
  callback = vim.schedule_wrap(function()
    if restored then
      recover_all()
      vim.api.nvim_del_autocmd(swaps)
      restore_view()
    end
    vim.api.nvim_create_autocmd({
      "BufEnter", "BufDelete", "BufWritePost", "CursorHold", "CursorHoldI", "DirChanged",
      "TabEnter", "TabClosed", "WinEnter", "WinClosed", "WinResized",
    }, { group = group, callback = save_soon })
    save_soon()
  end),
})
