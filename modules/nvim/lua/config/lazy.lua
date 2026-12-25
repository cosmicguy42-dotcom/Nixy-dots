local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local lazyrepo = "https://github.com/folke/lazy.nvim.git"
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({
      { "Failed to clone lazy.nvim:\n", "ErrorMsg" },
      { out, "WarningMsg" },
      { "\nPress any key to exit..." },
    }, true, {})
    vim.fn.getchar()
    os.exit(1)
  end
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  spec = {
    -- 1. Core LazyVim plugins & startup colorscheme hook
    {
      "LazyVim/LazyVim",
      import = "lazyvim.plugins",
      opts = {
        colorscheme = function()
          require("custom.theme_switcher").setup()
        end,
      },
    },
    -- 2. LazyVim extras (must come before user plugins)
    { import = "lazyvim.plugins.extras.editor.neo-tree" },
    -- 3. Custom plugins, curated colorschemes, and NvChad-style theme switcher
    { import = "plugins" },
  },
  defaults = {
    lazy = false,
    version = false, -- always use latest git commit (essential for Neovim 0.12+)
  },
  rocks = {
    enabled = false, -- NixOS does not use luarocks/hererocks
  },
  install = { colorscheme = { "tokyonight", "catppuccin", "habamax" } },
  checker = {
    enabled = true,
    notify = false,
  },
  performance = {
    rtp = {
      disabled_plugins = {
        "gzip",
        "tarPlugin",
        "tohtml",
        "tutor",
        "zipPlugin",
      },
    },
  },
})
