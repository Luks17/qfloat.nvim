if vim.g.loaded_qfloat then
  return
end
vim.g.loaded_qfloat = 1

vim.api.nvim_create_user_command('QfloatToggle', function()
  require('qfloat').toggle()
end, { desc = 'qfloat: toggle automatic preview' })

vim.api.nvim_create_user_command('QfloatShow', function()
  require('qfloat').show()
end, { desc = 'qfloat: show preview for entry under cursor' })

vim.api.nvim_create_user_command('QfloatClose', function()
  require('qfloat').close()
end, { desc = 'qfloat: close preview' })
