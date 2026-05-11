if vim.g.loaded_vimmasterv2 == 1 then
  return
end

vim.g.loaded_vimmasterv2 = 1

require("vimmaster").setup()
