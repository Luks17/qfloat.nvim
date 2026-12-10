local M = {}

M.defaults = {
  enabled = true,
  auto = true,
  height = 15,
  width = 'list',
  border = nil,
  position = 'auto',
  winblend = 0,
  show_title = true,
  title_pos = 'left',
  debounce_ms = 25,
  preview_context = true,
  highlight = true,
  mouse_support = true,
  keys = {
    scroll_down = '<C-f>',
    scroll_up = '<C-b>',
    toggle = 'zp',
    close = false,
  },
  should_preview = nil,
  win_options = {},
}

M._opts = nil
M._session_enabled = nil

local function deep_merge(dst, src)
  if type(src) ~= 'table' then
    return dst
  end
  for k, v in pairs(src) do
    if type(v) == 'table' and type(dst[k]) == 'table' and not vim.islist(v) then
      deep_merge(dst[k], v)
    else
      dst[k] = vim.deepcopy(v)
    end
  end
  return dst
end

local function validate(o)
  local function is_bool(v)
    return type(v) == 'boolean'
  end
  local function is_number(v)
    return type(v) == 'number'
  end
  if not is_bool(o.enabled) then
    return false, 'enabled must be a boolean'
  end
  if not is_bool(o.auto) then
    return false, 'auto must be a boolean'
  end
  if not ((is_number(o.height) and o.height >= 1) or o.height == 'fill') then
    return false, "height must be a number >= 1 or 'fill'"
  end
  if not ((is_number(o.width) and o.width >= 1) or o.width == 'list') then
    return false, "width must be a number >= 1 or 'list'"
  end
  if o.border ~= nil and type(o.border) ~= 'string' and type(o.border) ~= 'table' then
    return false, 'border must be nil, a string or a table'
  end
  if o.position ~= 'auto' and o.position ~= 'above' and o.position ~= 'below' then
    return false, "position must be 'auto', 'above' or 'below'"
  end
  if not is_number(o.winblend) or o.winblend < 0 or o.winblend > 100 then
    return false, 'winblend must be a number between 0 and 100'
  end
  if not is_bool(o.show_title) then
    return false, 'show_title must be a boolean'
  end
  if o.title_pos ~= 'left' and o.title_pos ~= 'center' and o.title_pos ~= 'right' then
    return false, "title_pos must be 'left', 'center' or 'right'"
  end
  if not is_number(o.debounce_ms) or o.debounce_ms < 0 then
    return false, 'debounce_ms must be a number >= 0'
  end
  if not is_bool(o.preview_context) then
    return false, 'preview_context must be a boolean'
  end
  if not is_bool(o.highlight) then
    return false, 'highlight must be a boolean'
  end
  if not is_bool(o.mouse_support) then
    return false, 'mouse_support must be a boolean'
  end
  if o.keys ~= nil then
    if type(o.keys) ~= 'table' then
      return false, 'keys must be a table'
    end
    local key_names = { 'scroll_down', 'scroll_up', 'toggle', 'close' }
    for _, name in ipairs(key_names) do
      local v = o.keys[name]
      if v ~= nil and v ~= false and type(v) ~= 'string' then
        return false, ('keys.%s must be a string or false'):format(name)
      end
    end
  end
  if o.should_preview ~= nil and type(o.should_preview) ~= 'function' then
    return false, 'should_preview must be a function or nil'
  end
  if o.win_options ~= nil and type(o.win_options) ~= 'table' then
    return false, 'win_options must be a table'
  end
  return true
end

local function merged(user)
  local opts = vim.deepcopy(M.defaults)
  deep_merge(opts, vim.g.qfloat)
  deep_merge(opts, user)
  return opts
end

function M.get()
  if M._opts then
    return M._opts
  end
  local opts = merged(nil)
  local ok, err = validate(opts)
  if not ok then
    vim.notify(('qfloat: invalid configuration (%s); using defaults'):format(err), vim.log.levels.ERROR)
    opts = vim.deepcopy(M.defaults)
  end
  M._opts = opts
  return opts
end

-- Merge defaults < vim.g.qfloat < user opts. Does not mutate defaults.
function M.setup(user)
  if user ~= nil and type(user) ~= 'table' then
    vim.notify('qfloat: setup() expects a table or nil', vim.log.levels.ERROR)
    return false
  end
  local opts = merged(user)
  local ok, err = validate(opts)
  if not ok then
    vim.notify(('qfloat: invalid configuration (%s)'):format(err), vim.log.levels.ERROR)
    return false
  end
  M._opts = opts
  M._session_enabled = nil
  return true
end

function M.is_enabled()
  if M._session_enabled ~= nil then
    return M._session_enabled
  end
  return M.get().enabled
end

function M.toggle()
  M._session_enabled = not M.is_enabled()
  return M._session_enabled
end

return M
