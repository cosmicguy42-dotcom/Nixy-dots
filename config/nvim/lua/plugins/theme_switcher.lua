local function register()
  local function complete(lead)
    local s, out = require("custom.theme_switcher"), { "nixos", "omarchy" }
    for _, t in ipairs(s.themes) do
      out[#out + 1] = t.id
      if t.colorscheme ~= t.id then out[#out + 1] = t.colorscheme end
    end
    return vim.tbl_filter(function(x) return x:find(lead, 1, true) == 1 end, out)
  end
  local function cmd(c)
    local s, a = require("custom.theme_switcher"), vim.trim(c.args or "")
    if a == "" then s.open() else s.set_theme(a, { persist = true, notify = true }) end
  end
  for _, name in ipairs({ "NvTheme", "ThemeSwitcher" }) do
    pcall(vim.api.nvim_create_user_command, name, cmd, { nargs = "?", complete = complete, desc = "Open NixOS Theme Switcher" })
  end
  vim.keymap.set("n", "<leader>th", function() require("custom.theme_switcher").open() end, { desc = "Theme Switcher (NvChad style)" })
  vim.keymap.set("n", "<leader>uC", function() require("custom.theme_switcher").open() end, { desc = "Theme Switcher (NvChad style)" })
  vim.keymap.set("n", "<leader>tO", function() require("custom.theme_switcher").enable_omarchy_sync({ notify = true }) end, { desc = " Sync Theme with NixOS System" })
  vim.keymap.set("n", "<leader>tn", function() require("custom.theme_switcher").cycle(1) end, { desc = "Next Curated Theme" })
  vim.keymap.set("n", "<leader>tp", function() require("custom.theme_switcher").cycle(-1) end, { desc = "Prev Curated Theme" })
end

return {
  {
    "nvim-telescope/telescope.nvim",
    init = register,
    keys = {
      { "<leader>th", function() require("custom.theme_switcher").open() end, desc = "Theme Switcher (NvChad style)" },
      { "<leader>uC", function() require("custom.theme_switcher").open() end, desc = "Theme Switcher (NvChad style)" },
    },
  },
  { "folke/which-key.nvim", optional = true, opts = { spec = { { "<leader>t", group = "themes", icon = { icon = " ", color = "cyan" } } } } },
}
