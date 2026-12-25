-- Registers :NvTheme / :ThemeSwitcher commands, eager keymaps (<leader>th, <leader>uC, <leader>tO),
-- and which-key group labels for the NvChad-style live-preview Theme Switcher + Omarchy sync.

local function register_commands_and_keys()
  local function cmd_complete(arglead)
    local switcher = require("custom.theme_switcher")
    local candidates = { "nixos", "omarchy" }
    for _, t in ipairs(switcher.themes) do
      candidates[#candidates + 1] = t.id
      if t.colorscheme ~= t.id then
        candidates[#candidates + 1] = t.colorscheme
      end
    end
    return vim.tbl_filter(function(item)
      return item:find(arglead, 1, true) == 1
    end, candidates)
  end

  local function run_theme_cmd(cmd_opts)
    local switcher = require("custom.theme_switcher")
    local arg = vim.trim(cmd_opts.args or "")
    if arg == "" then
      switcher.open()
    else
      switcher.set_theme(arg, { persist = true, notify = true })
    end
  end

  pcall(vim.api.nvim_create_user_command, "NvTheme", run_theme_cmd, {
    nargs = "?",
    complete = cmd_complete,
    desc = "Open NvChad-style live-preview Theme Switcher (or apply a theme / 'omarchy')",
  })

  pcall(vim.api.nvim_create_user_command, "ThemeSwitcher", run_theme_cmd, {
    nargs = "?",
    complete = cmd_complete,
    desc = "Open NvChad-style live-preview Theme Switcher (or apply a theme / 'omarchy')",
  })

  vim.keymap.set("n", "<leader>th", function()
    require("custom.theme_switcher").open()
  end, { desc = "Theme Switcher (NvChad style)" })

  vim.keymap.set("n", "<leader>uC", function()
    require("custom.theme_switcher").open()
  end, { desc = "Theme Switcher (NvChad style)" })

  vim.keymap.set("n", "<leader>tO", function()
    require("custom.theme_switcher").enable_omarchy_sync({ notify = true })
  end, { desc = " Sync Theme with NixOS System" })

  vim.keymap.set("n", "<leader>tn", function()
    require("custom.theme_switcher").cycle(1)
  end, { desc = "Next Curated Theme" })

  vim.keymap.set("n", "<leader>tp", function()
    require("custom.theme_switcher").cycle(-1)
  end, { desc = "Prev Curated Theme" })
end

return {
  {
    "nvim-telescope/telescope.nvim",
    init = function()
      register_commands_and_keys()
    end,
    keys = {
      {
        "<leader>th",
        function()
          require("custom.theme_switcher").open()
        end,
        desc = "Theme Switcher (NvChad style)",
      },
      {
        "<leader>uC",
        function()
          require("custom.theme_switcher").open()
        end,
        desc = "Theme Switcher (NvChad style)",
      },
    },
  },
  {
    "folke/which-key.nvim",
    optional = true,
    opts = {
      spec = {
        { "<leader>t", group = "themes", icon = { icon = " ", color = "cyan" } },
      },
    },
  },
}
