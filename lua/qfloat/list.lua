local M = {}

function M.win_info(win)
  if not win or not vim.api.nvim_win_is_valid(win) then
    return nil
  end
  local infos = vim.fn.getwininfo(win)
  if type(infos) ~= 'table' or #infos == 0 then
    return nil
  end
  return infos[1]
end

function M.is_list_win(win)
  local info = M.win_info(win)
  return info ~= nil and (info.quickfix == 1 or info.loclist == 1)
end

-- Resolve the item under the cursor in a quickfix/location window.
-- Returns a normalized item table, or nil when there is nothing to preview.
-- Cursor line is used directly as the list index; that also works for
-- Quicker-expanded lists, where context lines are list entries too.
function M.resolve(win)
  win = win or vim.api.nvim_get_current_win()
  local info = M.win_info(win)
  if not info or (info.quickfix ~= 1 and info.loclist ~= 1) then
    return nil
  end

  local ok_cursor, cursor = pcall(vim.api.nvim_win_get_cursor, win)
  if not ok_cursor or type(cursor) ~= 'table' then
    return nil
  end
  local line = cursor[1]

  local ok, result
  if info.loclist == 1 then
    if win == vim.api.nvim_get_current_win() then
      ok, result = pcall(vim.fn.getloclist, 0, { idx = line, all = true })
    else
      ok, result = pcall(vim.fn.getloclist, win, { idx = line, all = true })
    end
  else
    ok, result = pcall(vim.fn.getqflist, { idx = line, all = true })
  end
  if not ok or type(result) ~= 'table' or type(result.items) ~= 'table' or #result.items == 0 then
    return nil
  end

  local item = result.items[1]
  if type(item) ~= 'table' then
    return nil
  end

  local user_data = type(item.user_data) == 'table' and item.user_data or {}
  local bufnr = item.bufnr or 0
  if bufnr == 0 and type(user_data.bufnr) == 'number' then
    bufnr = user_data.bufnr
  end

  local lnum = item.lnum or 0
  if lnum == 0 and type(user_data.lnum) == 'number' then
    lnum = user_data.lnum
  end
  -- Quicker context entries (valid == 0): user_data.lnum, when present,
  -- names the line to preview.
  if item.valid == 0 and type(user_data.lnum) == 'number' and user_data.lnum > 0 then
    lnum = user_data.lnum
  end

  local col = item.col or 0
  if col == 0 and type(user_data.col) == 'number' then
    col = user_data.col
  end

  return {
    bufnr = bufnr,
    lnum = lnum,
    col = col,
    end_col = item.end_col,
    text = item.text,
    valid = item.valid,
    pattern = item.pattern,
    module = item.module,
    raw = item,
  }
end

return M
