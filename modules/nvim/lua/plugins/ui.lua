-- LazyVim UI Polish (Centered NixOS Edition):
-- - Centered (`row = nil`, `width = 60`) 6-line NixOS snowflake + NIXOS header on Snacks dashboard
-- - Balanced spacing (`padding = 2`, `gap = 1`) with the 5 essential shortcuts ONLY
--   (Find File, New File, Find Text, Recent Files, Config — no Theme/Quit/Restore clutter)
-- - Both Neo-tree (<leader>e) and Snacks Explorer (<leader>fS) ready
-- - Lualine auto-adapting statusline with NixOS (``) system-sync theme badge

return {
  {
    "folke/snacks.nvim",
    opts = function(_, opts)
      opts = opts or {}
      opts.explorer = opts.explorer or { enabled = true }
      opts.dashboard = opts.dashboard or {}
      opts.dashboard.width = 60
      opts.dashboard.row = nil -- Dynamically center vertically in the middle of the screen
      opts.dashboard.col = nil -- Dynamically center horizontally in the middle of the screen
      opts.dashboard.preset = opts.dashboard.preset or {}
      opts.dashboard.preset.header = table.concat({
        "  ▟█▙    ▜█▛     ███╗   ██╗██╗██╗  ██╗ ██████╗ ███████╗ ",
        " ▟███▙  ▟███▙    ████╗  ██║██║╚██╗██╔╝██╔═══██╗██╔════╝ ",
        "▟█▛▜██▙▟██▛▜█▙   ██╔██╗ ██║██║ ╚███╔╝ ██║   ██║███████╗ ",
        "▜█▙▟██▛▜██▙▟█▛   ██║╚██╗██║██║ ██╔██╗ ██║   ██║╚════██║ ",
        " ▜███▛  ▜███▛    ██║ ╚████║██║██╔╝ ██╗╚██████╔╝███████║ ",
        "  ▜█▛    ▟█▙     ╚═╝  ╚═══╝╚═╝╚═╝  ╚═╝ ╚═════╝ ╚══════╝ ",
      }, "\n")

      -- Essential shortcuts ONLY (no Theme, Quit, or Restore Session entries)
      opts.dashboard.preset.keys = {
        { icon = " ", key = "f", desc = "Find File", action = ":lua Snacks.dashboard.pick('files')" },
        { icon = " ", key = "n", desc = "New File", action = ":ene | startinsert" },
        { icon = " ", key = "g", desc = "Find Text", action = ":lua Snacks.dashboard.pick('live_grep')" },
        { icon = " ", key = "r", desc = "Recent Files", action = ":lua Snacks.dashboard.pick('oldfiles')" },
        {
          icon = " ",
          key = "c",
          desc = "Config",
          action = ":lua Snacks.dashboard.pick('files', {cwd = vim.fn.stdpath('config')})",
        },
      }

      opts.dashboard.sections = {
        { section = "header", padding = 2 },
        { section = "keys", gap = 1, padding = 2 },
        { section = "startup" },
      }
      return opts
    end,
    keys = {
      -- Route <leader>uC to our NvChad-style live-preview Theme Switcher
      {
        "<leader>uC",
        function()
          require("custom.theme_switcher").open()
        end,
        desc = "Theme Switcher (NvChad style)",
      },
      -- Keep Snacks.explorer accessible alongside Neo-tree (<leader>e)
      {
        "<leader>fS",
        function()
          Snacks.explorer({ cwd = LazyVim.root() })
        end,
        desc = "Explorer Snacks (Root Dir)",
      },
    },
  },

  {
    "nvim-lualine/lualine.nvim",
    opts = function(_, opts)
      opts.options = opts.options or {}
      opts.options.theme = "auto"
      opts.sections = opts.sections or {}
      opts.sections.lualine_x = opts.sections.lualine_x or {}
      table.insert(opts.sections.lualine_x, 1, {
        function()
          local ok, switcher = pcall(require, "custom.theme_switcher")
          return ok and switcher.statusline_badge() or ""
        end,
        color = function()
          return { fg = Snacks.util.color("Special") }
        end,
      })
      return opts
    end,
  },

  -- Disable Catppuccin's static bufferline highlight override table so live-switching
  -- between Catppuccin, matugen, Omarchy palettes, and other dark/light themes updates cleanly.
  {
    "akinsho/bufferline.nvim",
    optional = true,
    opts = function(_, opts)
      opts.highlights = nil
      return opts
    end,
  },
}
