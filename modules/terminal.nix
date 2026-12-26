# ==============================================================================
# Module: terminal.nix
# Tmux clipboard helper & collision-proof Catppuccin plugin link; configs live in ../config/
# ==============================================================================

{
  config,
  lib,
  pkgs,
  ...
}:

let
  tmuxClipPkg = pkgs.writeShellApplication {
    name = "tmux-clip";
    runtimeInputs = with pkgs; [
      coreutils
      wl-clipboard
      xclip
    ];
    text = ''
      runtime_dir="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
      if [ -n "''${WAYLAND_DISPLAY:-}" ] && [ -S "$runtime_dir/$WAYLAND_DISPLAY" ]; then
        exec wl-copy >/dev/null 2>&1
      fi
      export DISPLAY="''${DISPLAY:-:0}"
      if [ -z "''${XAUTHORITY:-}" ] || [ ! -r "''${XAUTHORITY:-}" ]; then
        for cand in "$runtime_dir"/xauth_*; do
          if [ -r "$cand" ]; then
            export XAUTHORITY="$cand"
            break
          fi
        done
      fi
      exec xclip -in -selection clipboard >/dev/null 2>&1
    '';
  };
in
{
  home.packages = [
    tmuxClipPkg
  ];

  home.activation.omarchyTmuxCatppuccin =
    lib.hm.dag.entryAfter
      [
        "writeBoundary"
        "linkGeneration"
      ]
      ''
        $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p "$HOME/.config/tmux/plugins/catppuccin"
        if [ -e "$HOME/.config/tmux/plugins/catppuccin/tmux" ] && [ ! -L "$HOME/.config/tmux/plugins/catppuccin/tmux" ]; then
          $DRY_RUN_CMD ${pkgs.coreutils}/bin/rm -rf "$HOME/.config/tmux/plugins/catppuccin/tmux"
        fi
        $DRY_RUN_CMD ${pkgs.coreutils}/bin/ln -sfn "${pkgs.tmuxPlugins.catppuccin}/share/tmux-plugins/catppuccin" "$HOME/.config/tmux/plugins/catppuccin/tmux"
      '';
}
