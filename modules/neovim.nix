# ==============================================================================
# Module: neovim.nix
# LazyVim + NvChad Theme Switcher live in ../config/nvim/ (deployed as writable files)
# ==============================================================================

{
  config,
  lib,
  pkgs,
  ...
}:

{
  home.packages = with pkgs; [
    neovim
    ripgrep
    fd
    lazygit
    nodejs
    tree-sitter
    clang
  ];
}
