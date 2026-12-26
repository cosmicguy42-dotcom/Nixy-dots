return {
  {
    "folke/snacks.nvim",
    opts = function(_, opts)
      opts = opts or {}
      opts.explorer = opts.explorer or { enabled = true }
      opts.dashboard = opts.dashboard or {}
      opts.dashboard.width, opts.dashboard.row, opts.dashboard.col = 60, nil, nil
      opts.dashboard.preset = opts.dashboard.preset or {}
      opts.dashboard.preset.header = table.concat({
        " ███╗   ██╗██╗██╗  ██╗ ██████╗ ███████╗ ",
        " ████╗  ██║██║╚██╗██╔╝██╔═══██╗██╔════╝ ",
        " ██╔██╗ ██║██║ ╚███╔╝ ██║   ██║███████╗ ",
        " ██║╚██╗██║██║ ██╔██╗ ██║   ██║╚════██║ ",
        " ██║ ╚████║██║██╔╝ ██╗╚██████╔╝███████║ ",
        " ╚═╝  ╚═══╝╚═╝╚═╝  ╚═╝ ╚═════╝ ╚══════╝ ",
      }, "\n")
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
      {
        "<leader>uC",
        function()
          require("custom.theme_switcher").open()
        end,
        desc = "Theme Switcher (NvChad style)",
      },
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
          local ok, s = pcall(require, "custom.theme_switcher")
          return ok and s.statusline_badge() or ""
        end,
        color = function()
          return { fg = Snacks.util.color("Special") }
        end,
      })
      return opts
    end,
  },
  {
    "akinsho/bufferline.nvim",
    optional = true,
    opts = function(_, opts)
      opts.highlights = nil
      return opts
    end,
  },
}
