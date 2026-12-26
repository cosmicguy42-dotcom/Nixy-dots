return {
  { "folke/tokyonight.nvim", lazy = false, priority = 1000, opts = { style = "night" } },
  {
    "catppuccin/nvim",
    name = "catppuccin",
    lazy = false,
    priority = 1000,
    opts = {
      flavour = "mocha",
      integrations = {
        blink_cmp = true, cmp = true, flash = true, gitsigns = true, grug_far = true,
        lsp_trouble = true, mason = true, mini = true, neotree = true, noice = true,
        snacks = true, telescope = { enabled = true }, treesitter = true, which_key = true,
      },
    },
  },
  { "rose-pine/neovim", name = "rose-pine", lazy = false, priority = 1000, opts = { variant = "main", dark_variant = "main" } },
  { "rebelot/kanagawa.nvim", lazy = false, priority = 1000, opts = { compile = false } },
  { "ellisonleao/gruvbox.nvim", lazy = false, priority = 1000, opts = { contrast = "" } },
  { "neanias/everforest-nvim", version = false, lazy = false, priority = 1000, config = function() require("everforest").setup({ background = "medium", italics = true }) end },
  { "shaunsingh/nord.nvim", lazy = false, priority = 1000 },
  { "AlexvZyl/nordic.nvim", lazy = false, priority = 1000 },
  { "EdenEast/nightfox.nvim", lazy = false, priority = 1000 },
  { "olimorris/onedarkpro.nvim", lazy = false, priority = 1000 },
  { "nyoom-engineering/oxocarbon.nvim", lazy = false, priority = 1000, build = false },
  { "ribru17/bamboo.nvim", lazy = false, priority = 1000, config = function() require("bamboo").setup({ style = "vulgaris" }) end },
  { "loctvl842/monokai-pro.nvim", lazy = false, priority = 1000, opts = { filter = "ristretto" } },
  { "kepano/flexoki-neovim", name = "flexoki", lazy = false, priority = 1000 },
}
