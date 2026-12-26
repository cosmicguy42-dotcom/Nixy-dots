{
  config,
  lib,
  pkgs,
  ...
}:

{
  home.activation.omarchySeedNeovim = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -f "$HOME/.config/nvim/init.lua" ]; then
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p "$HOME/.config/nvim"
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/cp -r "${./nvim}/." "$HOME/.config/nvim/"
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/chmod -R u+w "$HOME/.config/nvim"
    else
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p "$HOME/.config/nvim/colors"
      for c in "${./nvim}/colors"/*.lua; do
        bn="$(${pkgs.coreutils}/bin/basename "$c")"
        [ -f "$HOME/.config/nvim/colors/$bn" ] || { $DRY_RUN_CMD ${pkgs.coreutils}/bin/cp "$c" "$HOME/.config/nvim/colors/$bn"; $DRY_RUN_CMD ${pkgs.coreutils}/bin/chmod 0644 "$HOME/.config/nvim/colors/$bn"; }
      done
    fi
  '';
}
