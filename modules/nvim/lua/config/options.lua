-- Options are automatically loaded before lazy.nvim startup
-- Default LazyVim options: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua

vim.g.mapleader = " "
vim.g.maplocalleader = "\\"
vim.g.autoformat = true

local opt = vim.opt

opt.clipboard = "unnamedplus" -- Sync with system clipboard
opt.termguicolors = true -- True color support
opt.relativenumber = true -- Relative line numbers
opt.number = true -- Current line number
opt.cursorline = true -- Highlight current line
opt.scrolloff = 8 -- Lines of context vertically
opt.sidescrolloff = 8 -- Columns of context horizontally
opt.updatetime = 200 -- Snappy CursorHold & swap writes
opt.signcolumn = "yes" -- Prevent text shifting
opt.splitright = true
opt.splitbelow = true
opt.smoothscroll = true
