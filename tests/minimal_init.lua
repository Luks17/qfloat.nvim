local root = vim.fn.fnamemodify(vim.fn.expand('<sfile>:p'), ':h:h')
-- Only this repository, filtering the developer's personal config
-- directory out of the default runtimepath (keeping $VIMRUNTIME and the
-- lib/nvim entry that bundled parsers live under).
local config_dir = vim.fn.stdpath('config')
local kept = {}
for _, p in ipairs(vim.api.nvim_list_runtime_paths()) do
  if p:sub(1, #config_dir) ~= config_dir then
    kept[#kept + 1] = p
  end
end
table.insert(kept, 1, root)
vim.opt.runtimepath = table.concat(kept, ',')
vim.opt.packpath = root
vim.g.loaded_netrw = 1
vim.opt.swapfile = false
vim.cmd('filetype plugin on')
vim.cmd('runtime plugin/qfloat.lua')
