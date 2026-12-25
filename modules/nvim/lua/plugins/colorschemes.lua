-- Curated Omarchy & NvChad-favorite colorschemes
-- All configured with `lazy = false` and `priority = 1000` so every colorscheme
-- in the live-preview switcher and Omarchy sync loads instantly without errors.

return {
  -- 1. Tokyo Night (tokyonight-night, tokyonight-storm, tokyonight-moon, tokyonight-day)
  {
    "folke/tokyonight.nvim",
    lazy = false,
    priority = 1000,
    opts = {
      style = "night",
    },
  },

  -- 2. Catppuccin (catppuccin-mocha, catppuccin-macchiato, catppuccin-frappe, catppuccin-latte)
  {
    "catppuccin/nvim",
    name = "catppuccin",
    lazy = false,
    priority = 1000,
    opts = {
      flavour = "mocha",
      integrations = {
        blink_cmp = true,
        cmp = true,
        flash = true,
        gitsigns = true,
        grug_far = true,
        lsp_trouble = true,
        mason = true,
        mini = true,
        neotree = true,
        noice = true,
        snacks = true,
        telescope = { enabled = true },
        treesitter = true,
        which_key = true,
      },
    },
  },

  -- 3. Rose Pine (rose-pine, rose-pine-moon, rose-pine-dawn)
  {
    "rose-pine/neovim",
    name = "rose-pine",
    lazy = false,
    priority = 1000,
    opts = {
      variant = "main",
      dark_variant = "main",
    },
  },

  -- 4. Kanagawa (kanagawa-wave, kanagawa-dragon, kanagawa-lotus)
  {
    "rebelot/kanagawa.nvim",
    lazy = false,
    priority = 1000,
    opts = {
      compile = false,
    },
  },

  -- 5. Gruvbox (gruvbox dark & light)
  {
    "ellisonleao/gruvbox.nvim",
    lazy = false,
    priority = 1000,
    opts = {
      contrast = "",
    },
  },

  -- 6. Everforest (everforest dark & light)
  {
    "neanias/everforest-nvim",
    version = false,
    lazy = false,
    priority = 1000,
    config = function()
      require("everforest").setup({
        background = "medium",
        italics = true,
      })
    end,
  },

  -- 7a. Nord (nord)
  {
    "shaunsingh/nord.nvim",
    lazy = false,
    priority = 1000,
  },

  -- 7b. Nordic (nordic)
  {
    "AlexvZyl/nordic.nvim",
    lazy = false,
    priority = 1000,
  },

  -- 8. Nightfox (carbonfox, nightfox, nordfox, terafox, dawnfox)
  {
    "EdenEast/nightfox.nvim",
    lazy = false,
    priority = 1000,
  },

  -- 9. OneDark Pro (onedark, onedark_vivid, onedark_dark, onelight)
  {
    "olimorris/onedarkpro.nvim",
    lazy = false,
    priority = 1000,
  },

  -- 10. Oxocarbon (oxocarbon — Omarchy Matte Black)
  {
    "nyoom-engineering/oxocarbon.nvim",
    lazy = false,
    priority = 1000,
    build = false,
  },

  -- 11. Bamboo (bamboo, bamboo-light — Omarchy Osaka Jade)
  {
    "ribru17/bamboo.nvim",
    lazy = false,
    priority = 1000,
    config = function()
      require("bamboo").setup({
        style = "vulgaris",
      })
    end,
  },

  -- 12. Monokai Pro (monokai-pro-ristretto, monokai-pro — Omarchy Ristretto)
  {
    "loctvl842/monokai-pro.nvim",
    lazy = false,
    priority = 1000,
    opts = {
      filter = "ristretto",
    },
  },

  -- 13. Flexoki (flexoki-dark, flexoki-light — Omarchy Flexoki)
  {
    "kepano/flexoki-neovim",
    name = "flexoki",
    lazy = false,
    priority = 1000,
  },
}
