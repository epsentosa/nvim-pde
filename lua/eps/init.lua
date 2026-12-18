vim.loader.enable()
require('vim._core.ui2').enable({})
vim.g.mapleader = " "
vim.g.maplocalleader = " "

require("eps.pack") -- install + load plugins (vim.pack)
require("plugins") -- configure startup plugins (lua/plugins/init.lua)
require("eps.keymaps").default_keymaps()
require("eps.settings")
require("eps.colors")
require("eps.lsp")
require("eps.event")
require("eps.command")
require("eps.startup")
