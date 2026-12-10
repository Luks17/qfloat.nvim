local config = require('qfloat.config')
local list = require('qfloat.list')
local preview = require('qfloat.preview')

local M = {}
M._preview = preview
M._registered = false
M._buffer_keys = {}

local KEY_NAMES = { 'scroll_down', 'scroll_up', 'toggle', 'close' }

local function check_version()
  if vim.fn.has('nvim-0.12') == 1 then
    return true
  end
  vim.notify('qfloat.nvim requires Neovim 0.12 or 0.13 (latest two minors)', vim.log.levels.ERROR)
  return false
end
M._check_version = check_version

local function ensure_registered()
  if M._registered then
    return true
  end
  if not check_version() then
    return false
  end
  local group = vim.api.nvim_create_augroup('qfloat', { clear = false })

  vim.api.nvim_create_autocmd({ 'WinResized', 'VimResized' }, {
    group = group,
    callback = function()
      for _, win in ipairs(preview.list_windows()) do
        if vim.api.nvim_win_is_valid(win) and preview.is_open(win) then
          preview.refresh(win)
        end
      end
    end,
  })

  vim.api.nvim_create_autocmd('WinClosed', {
    group = group,
    callback = function(ev)
      local closed = tonumber(ev.file)
      if closed then
        preview.handle_win_closed(closed)
      end
    end,
  })

  vim.api.nvim_create_autocmd('WinLeave', {
    group = group,
    callback = function()
      local win = vim.api.nvim_get_current_win()
      if preview.is_open(win) then
        preview.close(win)
      end
    end,
  })

  M._registered = true
  return true
end
M._ensure_registered = ensure_registered

local function remove_keys(bufnr)
  local applied = M._buffer_keys[bufnr]
  if not applied then
    return
  end
  for _, lhs in ipairs(applied) do
    pcall(vim.keymap.del, 'n', lhs, { buffer = bufnr })
    pcall(vim.api.nvim_buf_del_keymap, bufnr, 'n', lhs)
  end
  M._buffer_keys[bufnr] = nil
end

local function apply_keys(bufnr)
  remove_keys(bufnr)
  local cfg = config.get()
  local applied = {}
  local function map(name, fn, desc)
    local lhs = cfg.keys and cfg.keys[name]
    if type(lhs) == 'string' and lhs ~= '' then
      vim.keymap.set('n', lhs, fn, { buffer = bufnr, silent = true, desc = desc })
      applied[#applied + 1] = lhs
    end
  end

  map('scroll_down', function()
    local win = vim.api.nvim_get_current_win()
    if list.is_list_win(win) then
      preview.scroll(win, 1)
    end
  end, 'qfloat: scroll preview down')

  map('scroll_up', function()
    local win = vim.api.nvim_get_current_win()
    if list.is_list_win(win) then
      preview.scroll(win, -1)
    end
  end, 'qfloat: scroll preview up')

  -- Mouse wheel (mouse_support): scroll the preview only while hovering
  -- it; otherwise re-feed the key unmapped so the window under the mouse
  -- scrolls natively.
  local function map_mouse(lhs, direction, desc)
    vim.keymap.set('n', lhs, function()
      local win = vim.api.nvim_get_current_win()
      if list.is_list_win(win) and preview.mouse_scroll(win, direction) then
        return
      end
      local keys = vim.api.nvim_replace_termcodes(lhs, true, false, true)
      vim.api.nvim_feedkeys(keys, 'n', false)
    end, { buffer = bufnr, silent = true, desc = desc })
    applied[#applied + 1] = lhs
  end

  if cfg.mouse_support ~= false then
    map_mouse('<ScrollWheelDown>', 1, 'qfloat: scroll preview down (mouse)')
    map_mouse('<ScrollWheelUp>', -1, 'qfloat: scroll preview up (mouse)')
  end

  map('toggle', function()
    M.toggle()
  end, 'qfloat: toggle preview')

  map('close', function()
    local win = vim.api.nvim_get_current_win()
    if list.is_list_win(win) then
      preview.close(win)
    else
      preview.close_all()
    end
  end, 'qfloat: close preview')

  M._buffer_keys[bufnr] = applied
end

function M._attach_buffer(bufnr)
  if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
    return false
  end
  if not check_version() then
    return false
  end
  if not ensure_registered() then
    return false
  end

  local group = vim.api.nvim_create_augroup('qfloat_qf_' .. bufnr, { clear = true })
  vim.api.nvim_create_autocmd('CursorMoved', {
    group = group,
    buffer = bufnr,
    callback = function()
      if not config.is_enabled() or not config.get().auto then
        return
      end
      local win = vim.api.nvim_get_current_win()
      if list.is_list_win(win) then
        preview.schedule(win)
      end
    end,
  })
  vim.api.nvim_create_autocmd({ 'BufDelete', 'BufWipeout' }, {
    group = group,
    buffer = bufnr,
    callback = function()
      preview.close_for_buffer(bufnr)
      M._buffer_keys[bufnr] = nil
    end,
  })

  apply_keys(bufnr)
  vim.b[bufnr].qfloat_initialized = true
  return true
end

function M.setup(opts)
  if not check_version() then
    return false
  end
  if not config.setup(opts) then
    return false
  end
  if not ensure_registered() then
    return false
  end
  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(bufnr) and vim.bo[bufnr].filetype == 'qf' then
      M._attach_buffer(bufnr)
    end
  end
  if not config.is_enabled() then
    preview.close_all()
  end
  return true
end

function M.toggle()
  if not check_version() then
    return false
  end
  ensure_registered()
  local enabled = config.toggle()
  if not enabled then
    preview.close_all()
  else
    local win = vim.api.nvim_get_current_win()
    if list.is_list_win(win) then
      preview.refresh(win, true)
    end
  end
  return enabled
end

function M.show()
  if not check_version() or not config.is_enabled() then
    return false
  end
  ensure_registered()
  local win = vim.api.nvim_get_current_win()
  if not list.is_list_win(win) then
    return false
  end
  return preview.show(win)
end

function M.close()
  local win = vim.api.nvim_get_current_win()
  if list.is_list_win(win) then
    preview.close(win)
  else
    preview.close_all()
  end
end

return M
