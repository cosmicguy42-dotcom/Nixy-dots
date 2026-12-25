# ==============================================================================
# Module: modules/neovim.nix
# Installs Neovim + Treesitter/LSP CLI toolchain and seeds the compact LazyVim
# configuration (`<=16`-line `24x80` dashboard + automatic `matugen` dynamic
# theme sync + NvChad live-preview theme switcher) into writable `~/.config/nvim`
# on fresh machines while keeping `lazy.nvim` & theme persistence 100% writable.
# ==============================================================================

{
  config,
  lib,
  pkgs,
  ...
}:

let
  nvimConfigSrc = ./nvim;
in
{
  home.packages = with pkgs; [
    neovim
    ripgrep
    fd
    lazygit
    nodejs
    tree-sitter
    clang
    (lib.hiPrio clang-tools)
    gnumake
    pkg-config
  ];

  # Deploy writable ~/.config/nvim on fresh machines without turning files into
  # read-only /nix/store symlinks (preserving lazy-lock.json & saved_theme.lua).
  home.activation.omarchySeedNeovim = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -f "$HOME/.config/nvim/init.lua" ]; then
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p "$HOME/.config/nvim"
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/cp -r "${nvimConfigSrc}/." "$HOME/.config/nvim/"
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/chmod -R u+w "$HOME/.config/nvim"
    fi
  '';
}
