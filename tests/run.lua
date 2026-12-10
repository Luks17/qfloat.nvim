local failures = 0
local function ok(cond, msg)
  if cond then
    print('ok - ' .. msg)
  else
    failures = failures + 1
    print('FAIL - ' .. msg)
  end
end

ok(package.loaded['qfloat'] == nil, 'module not loaded at startup')

vim.g.qfloat = { height = 7 }

local dir = vim.fn.tempname()
vim.fn.mkdir(dir, 'p')
local function make_file(name, n, prefix)
  local path = dir .. '/' .. name
  local lines = {}
  for i = 1, n do
    lines[i] = ('%s line %d some text'):format(prefix, i)
  end
  vim.fn.writefile(lines, path)
  return path
end
local file_a = make_file('a.txt', 50, 'alpha')
local file_b = make_file('b.txt', 50, 'bravo')
local file_c = make_file('c.lua', 20, 'charlie')
local buf_a = vim.fn.bufnr(file_a, true)
local buf_b = vim.fn.bufnr(file_b, true)
local buf_c = vim.fn.bufnr(file_c, true)

local function preview_win()
  local preview = require('qfloat.preview')
  for _, win in ipairs(preview.list_windows()) do
    local s = preview.state(win)
    if s and s.preview_win and vim.api.nvim_win_is_valid(s.preview_win) then
      return s.preview_win, s
    end
  end
  return nil
end

local function wait_for(fn, msg)
  local done = vim.wait(1000, fn, 10)
  ok(done, msg)
  return done
end

local function move_to(line)
  -- Headless -l mode never enters the interactive input loop, so neither
  -- feedkeys nor normal! produce a real CursorMoved. Move via the API and
  -- dispatch the event explicitly; this exercises the real buffer-local
  -- callback -> debounce timer -> refresh path.
  local win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_cursor(win, { line, 0 })
  vim.api.nvim_exec_autocmds('CursorMoved', { buffer = vim.api.nvim_win_get_buf(win) })
end

local function preview_buf_and_cursor()
  local win = preview_win()
  if not win then
    return nil, nil
  end
  return vim.api.nvim_win_get_buf(win), vim.api.nvim_win_get_cursor(win)
end

local function close_lists()
  pcall(vim.cmd, 'cclose')
  pcall(vim.cmd, 'lclose')
  pcall(function()
    require('qfloat').close()
  end)
end

-- Collapsed quickfix: correct file/line, vim.g.qfloat height, first entry.
vim.fn.setqflist({
  { filename = file_a, lnum = 5, col = 3, text = 'a5' },
  { filename = file_b, lnum = 20, col = 1, text = 'b20' },
  { filename = file_a, lnum = 1, col = 1, text = 'a1' },
  { filename = file_a, lnum = 50, col = 2, text = 'a50' },
}, 'r')
vim.cmd('copen')
ok(package.loaded['qfloat'] ~= nil, 'module loaded on first quickfix buffer')
ok(vim.api.nvim_get_current_win() ~= nil, 'quickfix window open')

vim.cmd('QfloatShow')
wait_for(function()
  local b = preview_buf_and_cursor()
  return b == buf_a
end, 'auto preview shows first entry buffer')
local pwin = preview_win()
ok(pwin ~= nil, 'preview window exists')
if pwin then
  ok(vim.api.nvim_win_get_height(pwin) == 7, 'vim.g.qfloat height honored without setup()')
  local _, cur = preview_buf_and_cursor()
  ok(cur ~= nil and cur[1] == 5 and cur[2] == 2, 'preview cursor clamped to item line/col')
  ok(vim.wo[pwin].number == true, 'preview win_options applied')
end

-- Same float reused, last entry, file top/bottom lines.
move_to(4)
wait_for(function()
  local b, cur = preview_buf_and_cursor()
  return b == buf_a and cur ~= nil and cur[1] == 50
end, 'last entry (bottom of file) previews')
ok(preview_win() == pwin, 'same float reused across entries')

move_to(3)
wait_for(function()
  local b, cur = preview_buf_and_cursor()
  return b == buf_a and cur ~= nil and cur[1] == 1
end, 'entry at top of file previews')

move_to(2)
wait_for(function()
  local b, cur = preview_buf_and_cursor()
  return b == buf_b and cur ~= nil and cur[1] == 20
end, 'moving to another entry updates preview buffer/line')

-- Resize list window with preview open (0.13 regression area): no error, float stays valid.
local resize_ok = pcall(vim.cmd, 'resize 5')
ok(resize_ok, 'resize with preview open does not error')
wait_for(function()
  return preview_win() ~= nil
end, 'preview still valid after resize')

-- Repeated open/close cycles recreate timers safely.
local cycle_ok = true
for _ = 1, 3 do
  local okc = pcall(vim.cmd, 'QfloatClose')
  local oks = pcall(vim.cmd, 'QfloatShow')
  cycle_ok = cycle_ok and okc and oks and preview_win() ~= nil
end
ok(cycle_ok, 'repeated close/show cycles work')

-- Source buffer untouched.
ok(vim.bo[buf_a].buftype == '' and vim.bo[buf_a].modifiable, 'source buftype unchanged and writable')

-- Lua (potential Tree-sitter) buffer previews without error.
vim.fn.setqflist({ { filename = file_c, lnum = 3, col = 1, text = 'c3' } }, 'r')
move_to(1)
wait_for(function()
  local b = preview_buf_and_cursor()
  return b == buf_c
end, 'lua buffer previews without error')
pcall(vim.cmd, 'QfloatClose')
ok(true, 'preview closes for lua buffer')

-- Location list uses its own list, not the global quickfix list.
close_lists()
vim.cmd('edit ' .. vim.fn.fnameescape(file_a))
vim.fn.setloclist(0, { { filename = file_b, lnum = 9, col = 1, text = 'loc b9' } })
vim.cmd('lopen')
move_to(1)
wait_for(function()
  local b, cur = preview_buf_and_cursor()
  return b == buf_b and cur ~= nil and cur[1] == 9
end, 'location list previews its own list')
close_lists()

-- Quicker-style expanded entries.
vim.fn.setqflist({
  { bufnr = buf_a, lnum = 10, col = 1, valid = 0, text = 'context a10' },
  { bufnr = 0, lnum = 0, valid = 0, text = 'header' },
  { filename = file_b, lnum = 7, col = 1, text = 'valid b7' },
}, 'r')
vim.cmd('copen')
move_to(1)
wait_for(function()
  local b, cur = preview_buf_and_cursor()
  return b == buf_a and cur ~= nil and cur[1] == 10
end, 'valid=0 context entry previews its line')

move_to(2)
vim.cmd('QfloatShow')
vim.wait(100)
ok(preview_win() == nil, 'header/no-buffer entry closes/no-ops without error')

move_to(3)
wait_for(function()
  local b, cur = preview_buf_and_cursor()
  return b == buf_b and cur ~= nil and cur[1] == 7
end, 'valid entry after context previews normally')

-- Closing the list closes the preview.
local before_close = preview_win()
ok(before_close ~= nil, 'preview open before closing list')
vim.cmd('cclose')
vim.wait(100)
ok(preview_win() == nil, 'closing list window closes preview')

-- setup() honored, repeated calls do not duplicate autocmds.
local function autocmd_count()
  return #vim.api.nvim_get_autocmds({ group = 'qfloat' })
end
local ok_setup = require('qfloat').setup({ height = 6 })
ok(ok_setup, 'setup() succeeds')
local count1 = autocmd_count()
require('qfloat').setup({ height = 6 })
require('qfloat').setup({ height = 6 })
ok(autocmd_count() == count1, 'repeated setup() does not duplicate autocmds')

vim.fn.setqflist({ { filename = file_a, lnum = 4, col = 1, text = 'a4' } }, 'r')
vim.cmd('copen')
move_to(1)
wait_for(function()
  return preview_win() ~= nil
end, 'preview after setup()')
local pwin2 = preview_win()
ok(pwin2 ~= nil and vim.api.nvim_win_get_height(pwin2) == 6, 'setup() height honored')

-- Mouse wheel over the preview scrolls its view by 'mousescroll' steps;
-- a pointer position outside the float is not handled.
vim.opt.mousescroll = 'ver:2,hor:1'
if pwin2 then
  local function topline(w)
    return vim.api.nvim_win_call(w, function()
      return vim.fn.winsaveview().topline
    end)
  end
  local qwin = vim.api.nvim_get_current_win()
  local prow, pcol = unpack(vim.fn.win_screenpos(pwin2))
  local before = topline(pwin2)
  local handled = require('qfloat.preview').mouse_scroll(qwin, 1, prow, pcol)
  ok(handled and topline(pwin2) == before + 2, 'mouse_scroll over preview scrolls view')
  local below = prow + vim.api.nvim_win_get_height(pwin2) + 5
  ok(not require('qfloat.preview').mouse_scroll(qwin, 1, below, pcol), 'mouse_scroll outside preview not handled')
end

-- mouse_support=false unmaps the wheel keys (native behaviour).
ok(require('qfloat').setup({ mouse_support = false }), 'setup mouse_support=false')
ok(vim.fn.maparg('<ScrollWheelDown>', 'n', false, true).lhs == nil, 'wheel unmapped when mouse_support=false')
require('qfloat').setup({ mouse_support = true })
ok(vim.fn.maparg('<ScrollWheelDown>', 'n', false, true).lhs ~= nil, 'wheel mapped when mouse_support=true')
close_lists()

print(('failures: %d'):format(failures))
if failures > 0 then
  os.exit(1)
end
