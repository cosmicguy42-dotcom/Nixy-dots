{ config, lib, pkgs, ... }:
{
  home.packages = [ pkgs.matugen ];
  xdg.configFile = {
    "omarchy/palettes.json".source = ./theme/palettes.json;
    "matugen/templates/quickshell-colors.json.tpl".source = ./theme/quickshell-colors.json.tpl;
    "matugen/config.toml".text = "[config]\nreload_apps = false\nfallback_color = \"#7aa2f7\"\nsource_color_index = 0\n[templates.omarchy]\ninput_path = \"~/.config/matugen/templates/quickshell-colors.json.tpl\"\noutput_path = \"~/.cache/theme/matugen-raw.json\"\npost_hook = \"sh -c 'export PATH=\\\"$HOME/.local/bin:$PATH\\\"; [ \\\"\\\${OMARCHY_MATUGEN_HOOK:-0}\\\" = \\\"1\\\" ] || omarchy-matugen --apply-raw --no-notify'\"\n";
  };
  home.activation.omarchyBootstrapMutableTheme = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p "$HOME/.config/quickshell" "$HOME/.cache/theme" "$HOME/.config/current-theme" "$HOME/.config/omarchy" "$HOME/.config/btop/themes" "$HOME/.config/kitty" "$HOME/.config/foot"
    for t in "$HOME/.config/quickshell/colors.json" "$HOME/.config/current-theme/colors.json" "$HOME/.config/current-theme/rofi.rasi" "$HOME/.config/current-theme/hyprland.conf" "$HOME/.config/current-theme/waybar.css" "$HOME/.config/current-theme/kitty.conf" "$HOME/.config/btop/themes/current.theme" "$HOME/.config/btop/themes/omarchy.theme" "$HOME/.config/kitty/current-theme.conf" "$HOME/.config/foot/current-theme.ini"; do
      [ -L "$t" ] && $DRY_RUN_CMD ${pkgs.coreutils}/bin/rm -f "$t"
    done
    [ -d "$HOME/.config/omarchy/current" ] && [ ! -L "$HOME/.config/omarchy/current" ] || $DRY_RUN_CMD ${pkgs.coreutils}/bin/ln -sfn "../current-theme" "$HOME/.config/omarchy/current"
    [ -L "$HOME/.cache/theme/colors.json" ] || [ -f "$HOME/.cache/theme/colors.json" ] || $DRY_RUN_CMD ${pkgs.coreutils}/bin/ln -sfn "../../.config/current-theme/colors.json" "$HOME/.cache/theme/colors.json"
    if [ ! -f "$HOME/.config/quickshell/colors.json" ] || [ ! -f "$HOME/.config/current-theme/hyprland.conf" ] || [ ! -f "$HOME/.config/current-theme/waybar.css" ]; then
      export PATH="$HOME/.local/bin:/etc/profiles/per-user/$USER/bin:$PATH"
      $DRY_RUN_CMD omarchy-theme set --no-notify tokyo-night >/dev/null 2>&1 || true
    fi
  '';
}
