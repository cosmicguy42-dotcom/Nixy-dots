local augroup = vim.api.nvim_create_augroup("omarchy_nvim_sync", { clear = true })

vim.api.nvim_create_autocmd({ "FocusGained", "VimResume" }, {
  group = augroup,
  callback = function()
    local ok, s = pcall(require, "custom.theme_switcher")
    if ok and s.state and s.state.mode == "omarchy" and not s.state.previewing then
      s.sync_omarchy({ force = false, notify = false })
    end
  end,
})

vim.api.nvim_create_autocmd("VimLeavePre", {
  group = augroup,
  callback = function()
    local ok, s = pcall(require, "custom.theme_switcher")
    if ok and s.stop_watcher then s.stop_watcher() end
  end,
})
