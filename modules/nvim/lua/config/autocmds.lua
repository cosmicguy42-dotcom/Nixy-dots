-- Autocmds are automatically loaded on the VeryLazy event
-- Default LazyVim autocmds: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua

local augroup = vim.api.nvim_create_augroup("omarchy_nvim_sync", { clear = true })

vim.api.nvim_create_autocmd({ "FocusGained", "VimResume" }, {
  group = augroup,
  desc = "Check Omarchy system theme on focus when in Omarchy sync mode",
  callback = function()
    local ok, switcher = pcall(require, "custom.theme_switcher")
    if ok and switcher.state and switcher.state.mode == "omarchy" and not switcher.state.previewing then
      switcher.sync_omarchy({ force = false, notify = false })
    end
  end,
})

vim.api.nvim_create_autocmd("VimLeavePre", {
  group = augroup,
  desc = "Clean up libuv fs_event watchers on exit",
  callback = function()
    local ok, switcher = pcall(require, "custom.theme_switcher")
    if ok and switcher.stop_watcher then
      switcher.stop_watcher()
    end
  end,
})
