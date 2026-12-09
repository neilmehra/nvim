vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1
vim.g.mapleader = " "

require "config.options"
require("config.loader").setup(require "config.manifest")
require "config.keymaps"
require "config.autocmds"
