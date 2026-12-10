local config = require('qfloat.config')
local list = require('qfloat.list')

local M = {}

local states = {}
local ns = nil
local hl_defined = false

local function get_ns()
  if not ns then
    ns = vim.api.nvim_create_namespace('qfloat')
  end
  return ns
end

local function ensure_hl()
  if hl_defined then
    return
  end
  hl_defined = true
  pcall(vim.api.nvim_set_hl, 0, 'QfloatPreview', { link = 'Visual' })
end

local function state_for(win)
  local s = states[win]
  if not s then
    s = {
      list_win = win,
      preview_win = nil,
      bufnr = nil,
      idx = nil,
      lnum = nil,
      col = nil,
      timer = nil,
      enabled = true,
    }
    states[win] = s
  end
  return s
end

local function clamp(v, lo, hi)
  if v < lo then
    return lo
  end
  if v > hi then
    return hi
  end
  return v
end

local function cancel_timer(s)
  local timer = s.timer
  s.timer = nil
  if timer and not timer:is_closing() then
    pcall(function()
      timer:stop()
      timer:close()
    end)
  end
end

local function clear_hl(bufnr)
  if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
    pcall(vim.api.nvim_buf_clear_namespace, bufnr, get_ns(), 0, -1)
  end
end

function M.list_windows()
  local wins = {}
  for win in pairs(states) do
    wins[#wins + 1] = win
  end
  return wins
end

function M.state(win)
  return states[win]
end

function M.is_open(win)
  local s = states[win]
  return s ~= nil and s.preview_win ~= nil and vim.api.nvim_win_is_valid(s.preview_win)
end

function M.close(win)
  local targets = {}
  if win then
    if states[win] then
      targets[#targets + 1] = states[win]
    end
  else
    for _, s in pairs(states) do
      targets[#targets + 1] = s
    end
  end
  for _, s in ipairs(targets) do
    cancel_timer(s)
    if s.preview_win and vim.api.nvim_win_is_valid(s.preview_win) then
      pcall(vim.api.nvim_win_close, s.preview_win, true)
    end
    clear_hl(s.bufnr)
    s.preview_win = nil
    s.bufnr = nil
    s.idx = nil
    s.lnum = nil
    s.col = nil
  end
end

function M.close_all()
  M.close(nil)
end

-- Forget state for a window that no longer exists (or a preview window
-- that was closed externally).
function M.handle_win_closed(winid)
  if not winid then
    return
  end
  if states[winid] then
    local s = states[winid]
    cancel_timer(s)
    if s.preview_win and vim.api.nvim_win_is_valid(s.preview_win) then
      pcall(vim.api.nvim_win_close, s.preview_win, true)
    end
    clear_hl(s.bufnr)
    states[winid] = nil
    return
  end
  for _, s in pairs(states) do
    if s.preview_win == winid then
      cancel_timer(s)
      clear_hl(s.bufnr)
      s.preview_win = nil
      s.bufnr = nil
      s.idx = nil
      s.lnum = nil
      s.col = nil
    end
  end
end

function M.close_for_buffer(bufnr)
  for win, s in pairs(states) do
    if vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == bufnr then
      cancel_timer(s)
      if s.preview_win and vim.api.nvim_win_is_valid(s.preview_win) then
        pcall(vim.api.nvim_win_close, s.preview_win, true)
      end
      clear_hl(s.bufnr)
      states[win] = nil
    end
  end
end

local function border_info(cfg)
  local border = cfg.border
  if border == nil then
    border = vim.o.winborder
  end
  if border == nil or border == '' or border == 'none' then
    return nil, 0, 0
  end
  return border, 2, 2
end

local function preview_title(cfg, bufnr, lnum)
  if not cfg.show_title then
    return nil
  end
  local name = vim.api.nvim_buf_get_name(bufnr)
  if name == '' then
    name = '[No Name]'
  else
    name = vim.fn.fnamemodify(name, ':~:.')
  end
  if lnum and lnum > 0 then
    return ('%s:%d'):format(name, lnum)
  end
  return name
end

-- Horizontal lists only: returns nil when there is no room to place a float.
local function compute_geometry(win, info, cfg, bufnr, lnum)
  local pos = vim.api.nvim_win_get_position(win)
  local list_row, list_col = pos[1], pos[2]
  local list_h, list_w = info.height, info.width
  local border, brows, bcols = border_info(cfg)
  local lines, cols = vim.o.lines, vim.o.columns

  local space_above = list_row - brows
  local space_below = lines - (list_row + list_h) - brows

  local side = cfg.position
  if side == 'auto' then
    if list_row + list_h >= lines then
      side = 'above'
    elseif list_row <= 0 then
      side = 'below'
    elseif space_above >= space_below then
      side = 'above'
    else
      side = 'below'
    end
  end

  local space = side == 'above' and space_above or space_below
  if space < 1 then
    return nil
  end

  local requested
  if cfg.height == 'fill' then
    requested = space
  else
    requested = math.floor(cfg.height)
  end
  local height = clamp(requested, 1, space)

  local width
  if cfg.width == 'list' then
    width = math.max(1, list_w - bcols)
  else
    width = math.floor(cfg.width)
  end
  width = clamp(width, 1, math.max(1, cols - bcols))

  local row
  if side == 'above' then
    row = list_row - height - brows
  else
    row = list_row + list_h
  end
  row = clamp(row, 0, math.max(0, lines - height - brows))

  local col = list_col
  local total_w = width + bcols
  if col + total_w > cols then
    col = cols - total_w
  end
  if col < 0 then
    col = 0
  end

  return {
    row = row,
    col = col,
    width = width,
    height = height,
    border = border,
    title = preview_title(cfg, bufnr, lnum),
    title_pos = cfg.show_title and cfg.title_pos or nil,
  }
end

local default_win_options = {
  number = true,
  relativenumber = false,
  cursorline = true,
  wrap = false,
  foldenable = false,
  scrolloff = 5,
}

local function apply_win_options(win, cfg)
  local opts = { winblend = cfg.winblend }
  for k, v in pairs(default_win_options) do
    opts[k] = v
  end
  for k, v in pairs(cfg.win_options or {}) do
    opts[k] = v
  end
  for k, v in pairs(opts) do
    pcall(function()
      vim.wo[win][k] = v
    end)
  end
end

function M.refresh(win, _force)
  win = win or vim.api.nvim_get_current_win()
  if not vim.api.nvim_win_is_valid(win) then
    return false
  end
  local cfg = config.get()
  if not config.is_enabled() then
    M.close(win)
    return false
  end

  local info = list.win_info(win)
  if not info or (info.quickfix ~= 1 and info.loclist ~= 1) then
    return false
  end
  -- Vertical list windows are a non-goal for the first release: they span
  -- (nearly) the full editor height without spanning the full width.
  if info.width < vim.o.columns and info.height >= vim.o.lines - 3 then
    M.close(win)
    return false
  end

  local item = list.resolve(win)
  if not item or item.bufnr == 0 or item.lnum == 0 then
    M.close(win)
    return false
  end
  if item.valid == 0 and not cfg.preview_context then
    M.close(win)
    return false
  end
  if not vim.api.nvim_buf_is_valid(item.bufnr) then
    M.close(win)
    return false
  end
  if cfg.should_preview then
    local ok, result = pcall(cfg.should_preview, item.bufnr, item, win)
    if not ok or not result then
      M.close(win)
      return false
    end
  end

  if not vim.fn.bufloaded(item.bufnr) then
    pcall(vim.fn.bufload, item.bufnr)
  end
  if not vim.api.nvim_buf_is_valid(item.bufnr) then
    M.close(win)
    return false
  end

  local geom = compute_geometry(win, info, cfg, item.bufnr, item.lnum)
  if not geom then
    M.close(win)
    return false
  end

  local s = state_for(win)
  if s.bufnr and s.bufnr ~= item.bufnr then
    clear_hl(s.bufnr)
  end

  if s.preview_win and vim.api.nvim_win_is_valid(s.preview_win) then
    local ok = pcall(vim.api.nvim_win_set_buf, s.preview_win, item.bufnr)
    if not ok then
      -- Loading can fail via BufReadPost autocmds (e.g. missing parser)
      -- yet leave the buffer loaded; one retry then succeeds.
      ok = pcall(vim.api.nvim_win_set_buf, s.preview_win, item.bufnr)
    end
    if not ok then
      M.close(win)
      return false
    end
    local set_cfg = {
      relative = 'editor',
      row = geom.row,
      col = geom.col,
      width = geom.width,
      height = geom.height,
      border = geom.border,
      title = geom.title,
      title_pos = geom.title_pos,
    }
    pcall(vim.api.nvim_win_set_config, s.preview_win, set_cfg)
  else
    local open_cfg = {
      relative = 'editor',
      row = geom.row,
      col = geom.col,
      width = geom.width,
      height = geom.height,
      border = geom.border,
      title = geom.title,
      title_pos = geom.title_pos,
      focusable = false,
    }
    local ok, new_win = pcall(vim.api.nvim_open_win, item.bufnr, false, open_cfg)
    if not ok then
      ok, new_win = pcall(vim.api.nvim_open_win, item.bufnr, false, open_cfg)
    end
    if not ok or not new_win or not vim.api.nvim_win_is_valid(new_win) then
      M.close(win)
      return false
    end
    s.preview_win = new_win
  end

  apply_win_options(s.preview_win, cfg)

  local line_count = vim.api.nvim_buf_line_count(item.bufnr)
  local lnum = clamp(item.lnum, 1, math.max(1, line_count))
  local line = vim.api.nvim_buf_get_lines(item.bufnr, lnum - 1, lnum, false)[1] or ''
  local max_col = #line
  local col0 = clamp((item.col or 1) - 1, 0, max_col)

  pcall(vim.api.nvim_win_set_cursor, s.preview_win, { lnum, col0 })
  pcall(vim.api.nvim_win_call, s.preview_win, function()
    vim.cmd('normal! zz')
  end)

  clear_hl(item.bufnr)
  if cfg.highlight then
    ensure_hl()
    local end_pos
    if item.end_col and item.end_col > (item.col or 0) then
      end_pos = { lnum - 1, clamp(item.end_col - 1, col0, max_col) }
    else
      end_pos = { lnum - 1, max_col }
    end
    if end_pos[2] > col0 then
      pcall(vim.hl.range, item.bufnr, get_ns(), { lnum - 1, col0 }, end_pos, {
        hl_group = 'QfloatPreview',
        priority = 200,
      })
    end
  end

  local ok_cursor, cursor = pcall(vim.api.nvim_win_get_cursor, win)
  s.bufnr = item.bufnr
  s.idx = ok_cursor and cursor[1] or nil
  s.lnum = lnum
  s.col = col0
  s.enabled = true
  return true
end

function M.show(win)
  return M.refresh(win, true)
end

function M.schedule(win)
  win = win or vim.api.nvim_get_current_win()
  if not vim.api.nvim_win_is_valid(win) then
    return
  end
  local cfg = config.get()
  local s = state_for(win)
  cancel_timer(s)
  if cfg.debounce_ms <= 0 then
    M.refresh(win)
    return
  end
  local timer = vim.uv.new_timer()
  if not timer then
    M.refresh(win)
    return
  end
  s.timer = timer
  local ok = pcall(function()
    timer:start(cfg.debounce_ms, 0, vim.schedule_wrap(function()
      if s.timer == timer then
        s.timer = nil
      end
      if not timer:is_closing() then
        pcall(function()
          timer:close()
        end)
      end
      if vim.api.nvim_win_is_valid(win) then
        M.refresh(win)
      end
    end))
  end)
  if not ok then
    cancel_timer(s)
    M.refresh(win)
  end
end

local function mousescroll_steps()
  -- 'mousescroll' ver count; omitted means the default of 3, 0 disables.
  return tonumber((vim.o.mousescroll or ''):match('ver:(%d+)')) or 3
end

-- Scroll the preview view by 'mousescroll' steps when the mouse pointer is
-- over the preview float. The float is not focusable, so mouse hit-testing
-- reports the window underneath it; the hover test therefore uses screen
-- geometry instead of getmousepos().winid. Returns false when the pointer
-- is not over the preview, so callers can fall back to native behaviour.
-- screenrow/screencol are 1-based and default to the current mouse position.
function M.mouse_scroll(win, direction, screenrow, screencol)
  win = win or vim.api.nvim_get_current_win()
  local s = states[win]
  if not s or not s.preview_win or not vim.api.nvim_win_is_valid(s.preview_win) then
    return false
  end
  local preview_win = s.preview_win
  if screenrow == nil or screencol == nil then
    local mp = vim.fn.getmousepos()
    screenrow, screencol = mp.screenrow, mp.screencol
  end
  local prow, pcol = unpack(vim.fn.win_screenpos(preview_win))
  local ph = vim.api.nvim_win_get_height(preview_win)
  local pw = vim.api.nvim_win_get_width(preview_win)
  local _, brows, bcols = border_info(config.get())
  local brow, bcol = math.floor(brows / 2), math.floor(bcols / 2)
  if screenrow < prow - brow or screenrow >= prow + ph + brow
    or screencol < pcol - bcol or screencol >= pcol + pw + bcol then
    return false
  end
  local steps = mousescroll_steps()
  if steps <= 0 then
    return true
  end
  local delta = steps * (direction < 0 and -1 or 1)
  local ok = pcall(vim.api.nvim_win_call, preview_win, function()
    local view = vim.fn.winsaveview()
    local line_count = vim.api.nvim_buf_line_count(vim.api.nvim_get_current_buf())
    local max_top = math.max(1, line_count - ph + 1)
    view.topline = clamp(view.topline + delta, 1, max_top)
    vim.fn.winrestview(view)
  end)
  return ok
end

function M.scroll(win, direction)
  win = win or vim.api.nvim_get_current_win()
  local s = states[win]
  if not s or not s.preview_win or not vim.api.nvim_win_is_valid(s.preview_win) then
    return false
  end
  local preview_win = s.preview_win
  local page = math.max(1, vim.api.nvim_win_get_height(preview_win) - 2)
  local delta = page * (direction < 0 and -1 or 1)
  local ok = pcall(vim.api.nvim_win_call, preview_win, function()
    local view = vim.fn.winsaveview()
    local line_count = vim.api.nvim_buf_line_count(vim.api.nvim_get_current_buf())
    view.lnum = clamp(view.lnum + delta, 1, math.max(1, line_count))
    view.topline = clamp(view.topline + delta, 1, math.max(1, line_count))
    vim.fn.winrestview(view)
  end)
  return ok
end

return M
