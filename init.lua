if vim.loader then
  vim.loader.enable()
end

vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g.loaded_node_provider = 0
vim.g.mapleader = " "

require "config.options"
require("config.loader").setup(require "config.manifest")
require "config.keymaps"
require "config.autocmds"
