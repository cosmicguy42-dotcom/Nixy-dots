{ config, lib, pkgs, ... }:
{
  home.packages = with pkgs; [
    neovim ripgrep fd lazygit nodejs tree-sitter clang (lib.hiPrio clang-tools) gnumake pkg-config
  ];

  home.activation.omarchySeedNeovim = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -f "$HOME/.config/nvim/init.lua" ]; then
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p "$HOME/.config/nvim"
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/cp -r "${./nvim}/." "$HOME/.config/nvim/"
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/chmod -R u+w "$HOME/.config/nvim"
    fi
  '';
}
