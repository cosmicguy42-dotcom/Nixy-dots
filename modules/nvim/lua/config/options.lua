vim.g.mapleader = " "
vim.g.maplocalleader = "\\"
vim.g.autoformat = true

-- Disable unused remote host providers for faster startup & zero extra processes
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g.loaded_node_provider = 0
vim.g.loaded_python3_provider = 0

local opt = vim.opt
opt.clipboard = "unnamedplus"
opt.termguicolors = true
opt.relativenumber = true
opt.number = true
opt.cursorline = true
opt.scrolloff = 8
opt.sidescrolloff = 8
opt.updatetime = 200
opt.signcolumn = "yes"
opt.splitright = true
opt.splitbelow = true
opt.smoothscroll = true
