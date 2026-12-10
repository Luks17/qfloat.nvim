if vim.b.qfloat_initialized then
  return
end

local ok, qfloat = pcall(require, 'qfloat')
if not ok then
  vim.notify('qfloat: failed to load: ' .. tostring(qfloat), vim.log.levels.ERROR)
  return
end

qfloat._attach_buffer(vim.api.nvim_get_current_buf())
