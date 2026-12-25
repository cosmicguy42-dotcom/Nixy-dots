-- Keymaps are automatically loaded on the VeryLazy event
-- Note: <leader>th, <leader>uC, <leader>tO are also registered eagerly at startup in lua/plugins/theme_switcher.lua

local map = vim.keymap.set

-- Comfortable escape in insert mode (preserved from previous config)
map("i", "jk", "<Esc>", { desc = "Exit insert mode", silent = true })

-- Theme Switcher & Omarchy Sync
map("n", "<leader>th", function()
  require("custom.theme_switcher").open()
end, { desc = "Theme Switcher (NvChad style)" })

map("n", "<leader>uC", function()
  require("custom.theme_switcher").open()
end, { desc = "Theme Switcher (NvChad style)" })

map("n", "<leader>tO", function()
  require("custom.theme_switcher").enable_omarchy_sync({ notify = true })
end, { desc = " Sync Theme with NixOS System" })

map("n", "<leader>tn", function()
  require("custom.theme_switcher").cycle(1)
end, { desc = "Next Curated Theme" })

map("n", "<leader>tp", function()
  require("custom.theme_switcher").cycle(-1)
end, { desc = "Prev Curated Theme" })
