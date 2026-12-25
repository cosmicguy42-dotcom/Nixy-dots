-- Editor, Treesitter, NixOS-aware LSP, and Multicursor setup

return {
  -- Ensure Nix and core parsers are included in Treesitter
  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      ensure_installed = {
        "nix",
      },
    },
  },

  -- Use native NixOS binaries where already installed in PATH (`clangd`, `rust-analyzer`)
  -- while allowing Mason (`nix-ld` enabled) to manage `lua_ls`, `stylua`, `shfmt`, etc.
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        clangd = vim.fn.executable("clangd") == 1 and { mason = false } or nil,
        rust_analyzer = vim.fn.executable("rust-analyzer") == 1 and { mason = false } or nil,
      },
    },
  },

  -- Multicursor support (preserved from user's previous config under non-conflicting <leader>m* bindings)
  {
    "jake-stewart/multicursor.nvim",
    branch = "1.0",
    event = "VeryLazy",
    keys = {
      {
        "<leader>mn",
        function()
          require("multicursor-nvim").matchAddCursor(1)
        end,
        mode = { "n", "x" },
        desc = "Multicursor: Add Next Match",
      },
      {
        "<leader>mN",
        function()
          require("multicursor-nvim").matchAddCursor(-1)
        end,
        mode = { "n", "x" },
        desc = "Multicursor: Add Prev Match",
      },
      {
        "<leader>ms",
        function()
          require("multicursor-nvim").matchSkipCursor(1)
        end,
        mode = { "n", "x" },
        desc = "Multicursor: Skip Next Match",
      },
      {
        "<leader>mS",
        function()
          require("multicursor-nvim").matchSkipCursor(-1)
        end,
        mode = { "n", "x" },
        desc = "Multicursor: Skip Prev Match",
      },
      {
        "<leader>mA",
        function()
          require("multicursor-nvim").matchAllAddCursors()
        end,
        mode = { "n", "x" },
        desc = "Multicursor: Add All Matches",
      },
      {
        "<C-q>",
        function()
          require("multicursor-nvim").toggleCursor()
        end,
        mode = { "n", "x" },
        desc = "Multicursor: Toggle Cursor",
      },
    },
    config = function()
      local mc = require("multicursor-nvim")
      mc.setup()

      vim.keymap.set("n", "<C-LeftMouse>", mc.handleMouse, { desc = "Multicursor: Mouse Add/Remove" })
      vim.keymap.set("n", "<C-LeftDrag>", mc.handleMouseDrag, { desc = "Multicursor: Mouse Drag" })
      vim.keymap.set("n", "<C-LeftRelease>", mc.handleMouseRelease, { desc = "Multicursor: Mouse Release" })

      mc.addKeymapLayer(function(layerSet)
        layerSet({ "n", "x" }, "<left>", mc.prevCursor, { desc = "Multicursor: Previous Cursor" })
        layerSet({ "n", "x" }, "<right>", mc.nextCursor, { desc = "Multicursor: Next Cursor" })
        layerSet({ "n", "x" }, "<leader>mx", mc.deleteCursor, { desc = "Multicursor: Delete Main Cursor" })
        layerSet("n", "<esc>", function()
          if not mc.cursorsEnabled() then
            mc.enableCursors()
          else
            mc.clearCursors()
          end
        end, { desc = "Multicursor: Enable or Clear" })
      end)
    end,
  },

  {
    "folke/which-key.nvim",
    optional = true,
    opts = {
      spec = {
        { "<leader>m", group = "multicursor" },
      },
    },
  },
}
