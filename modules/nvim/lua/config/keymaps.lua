local map = vim.keymap.set
map("i", "jk", "<Esc>", { desc = "Exit insert mode", silent = true })
map("n", "<leader>th", function() require("custom.theme_switcher").open() end, { desc = "Theme Switcher (NvChad style)" })
map("n", "<leader>uC", function() require("custom.theme_switcher").open() end, { desc = "Theme Switcher (NvChad style)" })
map("n", "<leader>tO", function() require("custom.theme_switcher").enable_omarchy_sync({ notify = true }) end, { desc = " Sync Theme with NixOS System" })
map("n", "<leader>tn", function() require("custom.theme_switcher").cycle(1) end, { desc = "Next Curated Theme" })
map("n", "<leader>tp", function() require("custom.theme_switcher").cycle(-1) end, { desc = "Prev Curated Theme" })
