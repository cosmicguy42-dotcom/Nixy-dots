# ==============================================================================
# Module: modules/theme.nix
# Unified Omarchy + Matugen dynamic theme engine (`set-theme`, `omarchy-matugen`,
# `omarchy-theme`, `omarchy-bar-toggle`), 25 official Omarchy palettes, Matugen templates,
# and Home Manager activation hook initializing writable regular files at:
#   - ~/.config/quickshell/colors.json
#   - ~/.cache/theme/colors.json
#   - ~/.config/current-theme/*
#   - ~/.config/omarchy/current/*
# (NEVER `/nix/store` symlinks — preserving inodes for live `FileView` watchers!)
# ==============================================================================

{
  config,
  lib,
  pkgs,
  ...
}:

let
  stripHash = c: lib.removePrefix "#" c;

  themes = {
    "tokyo-night" = {
      name = "tokyo-night";
      display_name = "Tokyo Night";
      variant = "dark";
      neovim_colorscheme = "tokyonight-night";
      tmux_flavor = "mocha";
      bg = "#1a1b26";
      bg_alt = "#16161e";
      surface = "#24283b";
      surface_alt = "#292e42";
      overlay = "#414868";
      fg = "#c0caf5";
      fg_dim = "#a9b1d6";
      muted = "#565f89";
      border = "#3b4261";
      accent = "#7aa2f7";
      accent_alt = "#bb9af7";
      red = "#f7768e";
      green = "#9ece6a";
      yellow = "#e0af68";
      blue = "#7aa2f7";
      magenta = "#bb9af7";
      cyan = "#7dcfff";
      orange = "#ff9e64";
      urgent = "#f7768e";
    };

    "catppuccin-latte" = {
      name = "catppuccin-latte";
      display_name = "Catppuccin Latte";
      variant = "light";
      neovim_colorscheme = "catppuccin-latte";
      tmux_flavor = "latte";
      bg = "#eff1f5";
      bg_alt = "#e6e9ef";
      surface = "#ccd0da";
      surface_alt = "#bcc0cc";
      overlay = "#acb0be";
      fg = "#4c4f69";
      fg_dim = "#5c5f77";
      muted = "#8c8fa1";
      border = "#bcc0cc";
      accent = "#1e66f5";
      accent_alt = "#8839ef";
      red = "#d20f39";
      green = "#40a02b";
      yellow = "#df8e1d";
      blue = "#1e66f5";
      magenta = "#8839ef";
      cyan = "#179299";
      orange = "#fe640b";
      urgent = "#d20f39";
    };

    "catppuccin" = {
      name = "catppuccin";
      display_name = "Catppuccin Mocha";
      variant = "dark";
      neovim_colorscheme = "catppuccin-mocha";
      tmux_flavor = "mocha";
      bg = "#1e1e2e";
      bg_alt = "#181825";
      surface = "#313244";
      surface_alt = "#45475a";
      overlay = "#585b70";
      fg = "#cdd6f4";
      fg_dim = "#bac2de";
      muted = "#6c7086";
      border = "#45475a";
      accent = "#89b4fa";
      accent_alt = "#cba6f7";
      red = "#f38ba8";
      green = "#a6e3a1";
      yellow = "#f9e2af";
      blue = "#89b4fa";
      magenta = "#cba6f7";
      cyan = "#94e2d5";
      orange = "#fab387";
      urgent = "#f38ba8";
    };

    "nord" = {
      name = "nord";
      display_name = "Nord";
      variant = "dark";
      neovim_colorscheme = "nord";
      tmux_flavor = "frappe";
      bg = "#2e3440";
      bg_alt = "#242933";
      surface = "#3b4252";
      surface_alt = "#434c5e";
      overlay = "#4c566a";
      fg = "#eceff4";
      fg_dim = "#d8dee9";
      muted = "#616e88";
      border = "#4c566a";
      accent = "#88c0d0";
      accent_alt = "#81a1c1";
      red = "#bf616a";
      green = "#a3be8c";
      yellow = "#ebcb8b";
      blue = "#81a1c1";
      magenta = "#b48ead";
      cyan = "#88c0d0";
      orange = "#d08770";
      urgent = "#bf616a";
    };

    "rose-pine" = {
      name = "rose-pine";
      display_name = "Rosé Pine";
      variant = "dark";
      neovim_colorscheme = "rose-pine";
      tmux_flavor = "mocha";
      bg = "#191724";
      bg_alt = "#1f1d2e";
      surface = "#26233a";
      surface_alt = "#312e49";
      overlay = "#403d52";
      fg = "#e0def4";
      fg_dim = "#908caa";
      muted = "#6e6a86";
      border = "#403d52";
      accent = "#c4a7e7";
      accent_alt = "#ebbcba";
      red = "#eb6f92";
      green = "#31748f";
      yellow = "#f6c177";
      blue = "#9ccfd8";
      magenta = "#c4a7e7";
      cyan = "#ebbcba";
      orange = "#f6c177";
      urgent = "#eb6f92";
    };

    "matte-black" = {
      name = "matte-black";
      display_name = "Matte Black";
      variant = "dark";
      neovim_colorscheme = "oxocarbon";
      tmux_flavor = "mocha";
      bg = "#121212";
      bg_alt = "#0a0a0a";
      surface = "#1e1e1e";
      surface_alt = "#262626";
      overlay = "#333333";
      fg = "#eaeaea";
      fg_dim = "#b8b8b8";
      muted = "#6e6e6e";
      border = "#2e2e2e";
      accent = "#e68e0d";
      accent_alt = "#78a9ff";
      red = "#ee5396";
      green = "#42be65";
      yellow = "#f1c21b";
      blue = "#78a9ff";
      magenta = "#be95ff";
      cyan = "#3ddbd9";
      orange = "#ff832b";
      urgent = "#ee5396";
    };

    "gruvbox" = {
      name = "gruvbox";
      display_name = "Gruvbox";
      variant = "dark";
      neovim_colorscheme = "gruvbox";
      tmux_flavor = "mocha";
      bg = "#282828";
      bg_alt = "#1d2021";
      surface = "#3c3836";
      surface_alt = "#504945";
      overlay = "#665c54";
      fg = "#ebdbb2";
      fg_dim = "#d5c4a1";
      muted = "#928374";
      border = "#504945";
      accent = "#fabd2f";
      accent_alt = "#83a598";
      red = "#fb4934";
      green = "#b8bb26";
      yellow = "#fabd2f";
      blue = "#83a598";
      magenta = "#d3869b";
      cyan = "#8ec07c";
      orange = "#fe8019";
      urgent = "#fb4934";
    };

    "everforest" = {
      name = "everforest";
      display_name = "Everforest";
      variant = "dark";
      neovim_colorscheme = "everforest";
      tmux_flavor = "macchiato";
      bg = "#2d353b";
      bg_alt = "#232a2e";
      surface = "#343f44";
      surface_alt = "#3d484d";
      overlay = "#475258";
      fg = "#d3c6aa";
      fg_dim = "#9da9a0";
      muted = "#7a8478";
      border = "#475258";
      accent = "#a7c080";
      accent_alt = "#7fbbb3";
      red = "#e67e80";
      green = "#a7c080";
      yellow = "#dbbc7f";
      blue = "#7fbbb3";
      magenta = "#d699b6";
      cyan = "#83c092";
      orange = "#e69875";
      urgent = "#e67e80";
    };

    "kanagawa" = {
      name = "kanagawa";
      display_name = "Kanagawa";
      variant = "dark";
      neovim_colorscheme = "kanagawa-wave";
      tmux_flavor = "mocha";
      bg = "#1f1f28";
      bg_alt = "#16161d";
      surface = "#2a2a37";
      surface_alt = "#363646";
      overlay = "#54546d";
      fg = "#dcd7ba";
      fg_dim = "#c8c093";
      muted = "#727169";
      border = "#363646";
      accent = "#7e9cd8";
      accent_alt = "#957fb8";
      red = "#e46876";
      green = "#98bb6c";
      yellow = "#e6c384";
      blue = "#7e9cd8";
      magenta = "#957fb8";
      cyan = "#7fb4ca";
      orange = "#ffa066";
      urgent = "#e82424";
    };

    "osaka-jade" = {
      name = "osaka-jade";
      display_name = "Osaka Jade";
      variant = "dark";
      neovim_colorscheme = "bamboo";
      tmux_flavor = "mocha";
      bg = "#111c18";
      bg_alt = "#0c1411";
      surface = "#1a2b24";
      surface_alt = "#233830";
      overlay = "#2f4a3f";
      fg = "#d9e6df";
      fg_dim = "#adc2b7";
      muted = "#5c7a6c";
      border = "#294238";
      accent = "#54c59f";
      accent_alt = "#a8d895";
      red = "#e67e80";
      green = "#71ce97";
      yellow = "#e5c76b";
      blue = "#6cb6bb";
      magenta = "#c998b8";
      cyan = "#54c59f";
      orange = "#e69875";
      urgent = "#e67e80";
    };

    "ristretto" = {
      name = "ristretto";
      display_name = "Ristretto";
      variant = "dark";
      neovim_colorscheme = "monokai-pro-ristretto";
      tmux_flavor = "mocha";
      bg = "#2c2525";
      bg_alt = "#211c1c";
      surface = "#372f2f";
      surface_alt = "#403838";
      overlay = "#5b5353";
      fg = "#fff1f3";
      fg_dim = "#c3b7b8";
      muted = "#72696a";
      border = "#463e3e";
      accent = "#f38d70";
      accent_alt = "#a8a9eb";
      red = "#fd6883";
      green = "#adda78";
      yellow = "#f9cc6c";
      blue = "#85dacc";
      magenta = "#a8a9eb";
      cyan = "#85dacc";
      orange = "#f38d70";
      urgent = "#fd6883";
    };

    "flexoki-light" = {
      name = "flexoki-light";
      display_name = "Flexoki Light";
      variant = "light";
      neovim_colorscheme = "flexoki-light";
      tmux_flavor = "latte";
      bg = "#fffcf0";
      bg_alt = "#f2f0e5";
      surface = "#e6e4d9";
      surface_alt = "#dad8ce";
      overlay = "#cecdc3";
      fg = "#100f0f";
      fg_dim = "#403e3c";
      muted = "#878580";
      border = "#dad8ce";
      accent = "#205ea6";
      accent_alt = "#5e409d";
      red = "#af3029";
      green = "#66800b";
      yellow = "#ad8301";
      blue = "#205ea6";
      magenta = "#a02f6f";
      cyan = "#24837b";
      orange = "#bc5215";
      urgent = "#af3029";
    };

    "afterglow" = {
      name = "afterglow";
      display_name = "Afterglow";
      variant = "dark";
      neovim_colorscheme = "matugen";
      tmux_flavor = "mocha";
      bg = "#05182e";
      bg_alt = "#031222";
      surface = "#0a2540";
      surface_alt = "#134e5a";
      overlay = "#134e5a";
      fg = "#f6dcac";
      fg_dim = "#a7c9c6";
      muted = "#2a6b78";
      border = "#134e5a";
      accent = "#faa968";
      accent_alt = "#8cbfb8";
      red = "#f85525";
      green = "#028391";
      yellow = "#e97b3c";
      blue = "#3f8f8a";
      magenta = "#3f8f8a";
      cyan = "#8cbfb8";
      orange = "#faa968";
      urgent = "#f85525";
    };

    "anduril-bluechip" = {
      name = "anduril-bluechip";
      display_name = "Anduril Bluechip";
      variant = "dark";
      neovim_colorscheme = "matugen";
      tmux_flavor = "mocha";
      bg = "#0a0b0c";
      bg_alt = "#060707";
      surface = "#1a1c1e";
      surface_alt = "#12254d";
      overlay = "#253863";
      fg = "#d6d4cd";
      fg_dim = "#e4e2dc";
      muted = "#4d4f52";
      border = "#282c30";
      accent = "#3d7bff";
      accent_alt = "#3fa9d6";
      red = "#d8414f";
      green = "#8fa67a";
      yellow = "#ba9f80";
      blue = "#3d7bff";
      magenta = "#8f8fc4";
      cyan = "#3fa9d6";
      orange = "#d08a55";
      urgent = "#f05d6b";
    };

    "ethereal" = {
      name = "ethereal";
      display_name = "Ethereal";
      variant = "dark";
      neovim_colorscheme = "matugen";
      tmux_flavor = "mocha";
      bg = "#060b1e";
      bg_alt = "#040816";
      surface = "#131a3a";
      surface_alt = "#252e56";
      overlay = "#252e56";
      fg = "#ffcead";
      fg_dim = "#c9b8a6";
      muted = "#6d7db6";
      border = "#252e56";
      accent = "#7d82d9";
      accent_alt = "#c89dc1";
      red = "#ed5b5a";
      green = "#92a593";
      yellow = "#e9bb4f";
      blue = "#7d82d9";
      magenta = "#c89dc1";
      cyan = "#a3bfd1";
      orange = "#eb8b54";
      urgent = "#ed5b5a";
    };

    "hackerman" = {
      name = "hackerman";
      display_name = "Hackerman";
      variant = "dark";
      neovim_colorscheme = "matugen";
      tmux_flavor = "mocha";
      bg = "#0b0c16";
      bg_alt = "#080910";
      surface = "#151828";
      surface_alt = "#1f253a";
      overlay = "#2d3450";
      fg = "#ddf7ff";
      fg_dim = "#b5c5db";
      muted = "#6a6e95";
      border = "#1f253a";
      accent = "#82fb9c";
      accent_alt = "#7cf8f7";
      red = "#50f872";
      green = "#4fe88f";
      yellow = "#50f7d4";
      blue = "#829dd4";
      magenta = "#86a7df";
      cyan = "#7cf8f7";
      orange = "#50f7a3";
      urgent = "#50f872";
    };

    "jade-horse" = {
      name = "jade-horse";
      display_name = "Jade Horse";
      variant = "dark";
      neovim_colorscheme = "matugen";
      tmux_flavor = "mocha";
      bg = "#142620";
      bg_alt = "#0f1e19";
      surface = "#203b31";
      surface_alt = "#2b5147";
      overlay = "#2b5147";
      fg = "#dfede5";
      fg_dim = "#bed6c9";
      muted = "#64887b";
      border = "#2b5147";
      accent = "#8bcbb1";
      accent_alt = "#86c7c5";
      red = "#d88d91";
      green = "#8bcbb1";
      yellow = "#c5cc91";
      blue = "#96b7d0";
      magenta = "#b7a1c8";
      cyan = "#86c7c5";
      orange = "#d2ab8d";
      urgent = "#d88d91";
    };

    "last-horizon" = {
      name = "last-horizon";
      display_name = "Last Horizon";
      variant = "dark";
      neovim_colorscheme = "matugen";
      tmux_flavor = "mocha";
      bg = "#0c0b0c";
      bg_alt = "#090809";
      surface = "#181618";
      surface_alt = "#282325";
      overlay = "#584e51";
      fg = "#fafcfb";
      fg_dim = "#cfd3cd";
      muted = "#584e51";
      border = "#584e51";
      accent = "#b59790";
      accent_alt = "#a5a0b6";
      red = "#c38b7b";
      green = "#87a9b0";
      yellow = "#6b5e73";
      blue = "#b59790";
      magenta = "#c4d8e2";
      cyan = "#a5a0b6";
      orange = "#c38b7b";
      urgent = "#c38b7b";
    };

    "lumon" = {
      name = "lumon";
      display_name = "Lumon";
      variant = "dark";
      neovim_colorscheme = "matugen";
      tmux_flavor = "mocha";
      bg = "#16242d";
      bg_alt = "#101b21";
      surface = "#1b2d40";
      surface_alt = "#243d56";
      overlay = "#304860";
      fg = "#d6e2ee";
      fg_dim = "#9dcae5";
      muted = "#4d86b0";
      border = "#243d56";
      accent = "#8bc9eb";
      accent_alt = "#b4e4f6";
      red = "#4d86b0";
      green = "#5e95bc";
      yellow = "#6fa4c9";
      blue = "#6fb8e3";
      magenta = "#8bc9eb";
      cyan = "#b4e4f6";
      orange = "#8bc9eb";
      urgent = "#73a6cb";
    };

    "lupine" = {
      name = "lupine";
      display_name = "Lupine";
      variant = "light";
      neovim_colorscheme = "matugen";
      tmux_flavor = "latte";
      bg = "#fafafa";
      bg_alt = "#ececec";
      surface = "#f0f0f0";
      surface_alt = "#e0e0e0";
      overlay = "#d0d0d0";
      fg = "#212121";
      fg_dim = "#424242";
      muted = "#757575";
      border = "#d0d0d0";
      accent = "#3264eb";
      accent_alt = "#8a4ad7";
      red = "#c900c4";
      green = "#4a2fd0";
      yellow = "#026fde";
      blue = "#3264eb";
      magenta = "#8a4ad7";
      cyan = "#0c67de";
      orange = "#026fde";
      urgent = "#c900c4";
    };

    "miasma" = {
      name = "miasma";
      display_name = "Miasma";
      variant = "dark";
      neovim_colorscheme = "matugen";
      tmux_flavor = "mocha";
      bg = "#222222";
      bg_alt = "#191919";
      surface = "#2c2c2c";
      surface_alt = "#383838";
      overlay = "#484848";
      fg = "#c2c2b0";
      fg_dim = "#8a8a7e";
      muted = "#666666";
      border = "#383838";
      accent = "#78824b";
      accent_alt = "#c9a554";
      red = "#685742";
      green = "#5f875f";
      yellow = "#b36d43";
      blue = "#78824b";
      magenta = "#bb7744";
      cyan = "#c9a554";
      orange = "#8d6242";
      urgent = "#b36d43";
    };

    "solitude" = {
      name = "solitude";
      display_name = "Solitude";
      variant = "dark";
      neovim_colorscheme = "matugen";
      tmux_flavor = "mocha";
      bg = "#101315";
      bg_alt = "#0c0e10";
      surface = "#181c1f";
      surface_alt = "#242a2e";
      overlay = "#343d41";
      fg = "#cacccc";
      fg_dim = "#a5aeb4";
      muted = "#4b4e55";
      border = "#242a2e";
      accent = "#798186";
      accent_alt = "#9fa5a9";
      red = "#de6145";
      green = "#9fa5a9";
      yellow = "#d9dbdc";
      blue = "#798186";
      magenta = "#aeaeae";
      cyan = "#707070";
      orange = "#c9c2b4";
      urgent = "#de6145";
    };

    "starship" = {
      name = "starship";
      display_name = "Starship";
      variant = "dark";
      neovim_colorscheme = "matugen";
      tmux_flavor = "mocha";
      bg = "#1c1c1e";
      bg_alt = "#161618";
      surface = "#2c2c2e";
      surface_alt = "#3a3a3c";
      overlay = "#48484a";
      fg = "#f5f5f7";
      fg_dim = "#d1d1d6";
      muted = "#8e8e93";
      border = "#3a3a3c";
      accent = "#ff9f0a";
      accent_alt = "#a6dcef";
      red = "#ff5f4a";
      green = "#ff9f0a";
      yellow = "#ffc27a";
      blue = "#8fb8de";
      magenta = "#ff8fa3";
      cyan = "#a6dcef";
      orange = "#ff6a3d";
      urgent = "#ff5f4a";
    };

    "vantablack" = {
      name = "vantablack";
      display_name = "Vantablack";
      variant = "dark";
      neovim_colorscheme = "matugen";
      tmux_flavor = "mocha";
      bg = "#000000";
      bg_alt = "#090909";
      surface = "#121212";
      surface_alt = "#1a1a1a";
      overlay = "#262626";
      fg = "#ffffff";
      fg_dim = "#ececec";
      muted = "#7a7a7a";
      border = "#1a1a1a";
      accent = "#8d8d8d";
      accent_alt = "#b0b0b0";
      red = "#a4a4a4";
      green = "#b6b6b6";
      yellow = "#cecece";
      blue = "#8d8d8d";
      magenta = "#9b9b9b";
      cyan = "#b0b0b0";
      orange = "#b9b9b9";
      urgent = "#cecece";
    };

    "white" = {
      name = "white";
      display_name = "White";
      variant = "light";
      neovim_colorscheme = "matugen";
      tmux_flavor = "latte";
      bg = "#ffffff";
      bg_alt = "#f5f5f5";
      surface = "#ebebeb";
      surface_alt = "#dcdcdc";
      overlay = "#c0c0c0";
      fg = "#000000";
      fg_dim = "#2a2a2a";
      muted = "#808080";
      border = "#d0d0d0";
      accent = "#6e6e6e";
      accent_alt = "#3e3e3e";
      red = "#2a2a2a";
      green = "#3a3a3a";
      yellow = "#4a4a4a";
      blue = "#1a1a1a";
      magenta = "#2e2e2e";
      cyan = "#3e3e3e";
      orange = "#4a4a4a";
      urgent = "#2a2a2a";
    };
  };

  mkThemeFiles =
    slug: t:
    let
      accHex = stripHash t.accent;
      accAltHex = stripHash t.accent_alt;
      brdHex = stripHash t.border;
      bgHex = stripHash t.bg;
      fgHex = stripHash t.fg;
      urgHex = stripHash t.urgent;
      magHex = stripHash t.magenta;
      cynHex = stripHash t.cyan;
      srfHex = stripHash t.surface;
      redHex = stripHash t.red;
      grnHex = stripHash t.green;
      ylwHex = stripHash t.yellow;
      bluHex = stripHash t.blue;
      fgDimHex = stripHash t.fg_dim;
      mutHex = stripHash t.muted;
      ovlHex = stripHash t.overlay;
    in
    {
      "themes/${slug}/colors.json".text = builtins.toJSON t + "\n";

      "themes/${slug}/colors.env".text = ''
        OMARCHY_THEME_NAME="${t.name}"
        OMARCHY_THEME_DISPLAY_NAME="${t.display_name}"
        OMARCHY_THEME_VARIANT="${t.variant}"
        OMARCHY_NEOVIM_COLORSCHEME="${t.neovim_colorscheme}"
        OMARCHY_TMUX_FLAVOR="${t.tmux_flavor}"
        OMARCHY_BG="${t.bg}"
        OMARCHY_BG_ALT="${t.bg_alt}"
        OMARCHY_SURFACE="${t.surface}"
        OMARCHY_SURFACE_ALT="${t.surface_alt}"
        OMARCHY_OVERLAY="${t.overlay}"
        OMARCHY_FG="${t.fg}"
        OMARCHY_FG_DIM="${t.fg_dim}"
        OMARCHY_MUTED="${t.muted}"
        OMARCHY_BORDER="${t.border}"
        OMARCHY_ACCENT="${t.accent}"
        OMARCHY_ACCENT_ALT="${t.accent_alt}"
        OMARCHY_RED="${t.red}"
        OMARCHY_GREEN="${t.green}"
        OMARCHY_YELLOW="${t.yellow}"
        OMARCHY_BLUE="${t.blue}"
        OMARCHY_MAGENTA="${t.magenta}"
        OMARCHY_CYAN="${t.cyan}"
        OMARCHY_ORANGE="${t.orange}"
        OMARCHY_URGENT="${t.urgent}"
      '';

      "themes/${slug}/hyprland.conf".text = ''
        general {
            col.active_border = rgba(${accHex}ee)
            col.inactive_border = rgba(${brdHex}aa)
        }
      '';

      "themes/${slug}/waybar.css".text = ''
        @define-color background ${t.bg};
        @define-color bg-alt ${t.bg_alt};
        @define-color surface ${t.surface};
        @define-color surface-alt ${t.surface_alt};
        @define-color overlay ${t.overlay};
        @define-color foreground ${t.fg};
        @define-color fg-dim ${t.fg_dim};
        @define-color muted ${t.muted};
        @define-color border ${t.border};
        @define-color accent ${t.accent};
        @define-color accent-alt ${t.accent_alt};
        @define-color urgent ${t.urgent};
        @define-color red ${t.red};
        @define-color green ${t.green};
        @define-color yellow ${t.yellow};
        @define-color blue ${t.blue};
        @define-color magenta ${t.magenta};
        @define-color cyan ${t.cyan};
        @define-color orange ${t.orange};
      '';

      "themes/${slug}/rofi.rasi".text = ''
        * {
            bg:             ${t.bg};
            bg-alt:         ${t.bg_alt};
            surface:        ${t.surface};
            surface-alt:    ${t.surface_alt};
            overlay:        ${t.overlay};
            fg:             ${t.fg};
            fg-dim:         ${t.fg_dim};
            fg-muted:       ${t.muted};
            border-col:     ${t.border};
            accent:         ${t.accent};
            accent-hover:   ${t.accent_alt};
            accent-alt:     ${t.accent_alt};
            urgent:         ${t.urgent};
            selected-fg:    ${t.bg};
        }
      '';

      "themes/${slug}/kitty.conf".text = ''
        foreground ${t.fg}
        background ${t.bg}
        selection_foreground ${t.fg}
        selection_background ${t.overlay}
        cursor ${t.accent}
        cursor_text_color ${t.bg}
        url_color ${t.accent}
        active_border_color ${t.accent}
        inactive_border_color ${t.border}
        bell_border_color ${t.urgent}
        active_tab_foreground ${t.bg}
        active_tab_background ${t.accent}
        inactive_tab_foreground ${t.muted}
        inactive_tab_background ${t.bg_alt}
        tab_bar_background ${t.bg_alt}
        color0 ${t.surface}
        color1 ${t.red}
        color2 ${t.green}
        color3 ${t.yellow}
        color4 ${t.blue}
        color5 ${t.magenta}
        color6 ${t.cyan}
        color7 ${t.fg_dim}
        color8 ${t.muted}
        color9 ${t.red}
        color10 ${t.green}
        color11 ${t.yellow}
        color12 ${t.blue}
        color13 ${t.magenta}
        color14 ${t.cyan}
        color15 ${t.fg}
      '';

      "themes/${slug}/foot.ini".text = ''
        [colors-dark]
        alpha=1.0
        background=${bgHex}
        foreground=${fgHex}
        selection-foreground=${fgHex}
        selection-background=${ovlHex}
        urls=${accHex}
        cursor=${bgHex} ${accHex}
        search-box-no-match=${bgHex} ${redHex}
        search-box-match=${bgHex} ${ylwHex}
        regular0=${srfHex}
        regular1=${redHex}
        regular2=${grnHex}
        regular3=${ylwHex}
        regular4=${bluHex}
        regular5=${magHex}
        regular6=${cynHex}
        regular7=${fgDimHex}
        bright0=${mutHex}
        bright1=${redHex}
        bright2=${grnHex}
        bright3=${ylwHex}
        bright4=${bluHex}
        bright5=${magHex}
        bright6=${cynHex}
        bright7=${fgHex}
      '';

      "themes/${slug}/btop.theme".text = ''
        theme[main_bg]="${t.bg}"
        theme[main_fg]="${t.fg}"
        theme[title]="${t.fg}"
        theme[hi_fg]="${t.accent}"
        theme[selected_bg]="${t.surface_alt}"
        theme[selected_fg]="${t.accent}"
        theme[inactive_fg]="${t.muted}"
        theme[graph_text]="${t.fg_dim}"
        theme[meter_bg]="${t.surface}"
        theme[proc_misc]="${t.cyan}"
        theme[cpu_box]="${t.border}"
        theme[mem_box]="${t.border}"
        theme[net_box]="${t.border}"
        theme[proc_box]="${t.border}"
        theme[div_line]="${t.border}"
        theme[temp_start]="${t.green}"
        theme[temp_mid]="${t.yellow}"
        theme[temp_end]="${t.red}"
        theme[cpu_start]="${t.cyan}"
        theme[cpu_mid]="${t.accent}"
        theme[cpu_end]="${t.magenta}"
        theme[free_start]="${t.green}"
        theme[free_mid]="${t.cyan}"
        theme[free_end]="${t.blue}"
        theme[cached_start]="${t.blue}"
        theme[cached_mid]="${t.accent_alt}"
        theme[cached_end]="${t.magenta}"
        theme[available_start]="${t.yellow}"
        theme[available_mid]="${t.orange}"
        theme[available_end]="${t.red}"
        theme[used_start]="${t.green}"
        theme[used_mid]="${t.yellow}"
        theme[used_end]="${t.red}"
        theme[download_start]="${t.green}"
        theme[download_mid]="${t.cyan}"
        theme[download_end]="${t.accent}"
        theme[upload_start]="${t.accent_alt}"
        theme[upload_mid]="${t.orange}"
        theme[upload_end]="${t.red}"
        theme[process_start]="${t.green}"
        theme[process_mid]="${t.accent}"
        theme[process_end]="${t.red}"
      '';

      "themes/${slug}/dunst-colors.conf".text = ''
        [global]
            frame_color = "${t.border}"
            separator_color = frame
            highlight = "${t.accent}"

        [urgency_low]
            background = "${t.bg}"
            foreground = "${t.fg_dim}"
            frame_color = "${t.border}"
            highlight = "${t.accent}"
            timeout = 4

        [urgency_normal]
            background = "${t.bg}"
            foreground = "${t.fg}"
            frame_color = "${t.accent}"
            highlight = "${t.accent}"
            timeout = 6

        [urgency_critical]
            background = "${t.surface}"
            foreground = "${t.fg}"
            frame_color = "${t.urgent}"
            highlight = "${t.urgent}"
            timeout = 0
      '';

      "themes/${slug}/mango-colors.conf".text = ''
        root_color=0x${bgHex}ff
        focus_color=0x${accHex}ff
        border_color=0x${brdHex}ff
        urgent_color=0x${urgHex}ff
        maximized_screen_color=0x${accHex}ff
        scratchpad_color=0x${accAltHex}ff
        global_color=0x${magHex}ff
        overlay_color=0x${cynHex}ff
      '';
    };

  allThemeConfigFiles = lib.foldl' (acc: slug: acc // mkThemeFiles slug themes.${slug}) { } (
    builtins.attrNames themes
  );

  omarchyMatugenPkg = pkgs.writeShellApplication {
    name = "omarchy-matugen";
    runtimeInputs = with pkgs; [
      coreutils
      findutils
      gnugrep
      gnused
      gawk
      jq
      procps
      matugen
      imagemagick
      quickshell
      kitty
      dunst
      libnotify
      glib
    ];
    text = builtins.readFile ./theme/omarchy-matugen.sh;
  };

  omarchyThemePkg = pkgs.writeShellApplication {
    name = "omarchy-theme";
    runtimeInputs = with pkgs; [
      coreutils
      findutils
      gnugrep
      gnused
      gawk
      jq
      procps
      libnotify
      glib
      rofi
      dunst
      quickshell
      kitty
      omarchyMatugenPkg
    ];
    text = builtins.readFile ./theme/omarchy-theme.sh;
  };

  setThemePkg = pkgs.writeShellApplication {
    name = "set-theme";
    runtimeInputs = [ omarchyThemePkg ];
    text = ''
      case "''${1:-}" in
        ""|-h|--help)
          echo "Usage: set-theme <theme-name|dynamic> | --list | --current | --menu | --next | --prev"
          exec omarchy-theme list --verbose
          ;;
        -l|--list|list)
          shift
          exec omarchy-theme list "$@"
          ;;
        -c|--current|current)
          shift
          exec omarchy-theme current "$@"
          ;;
        -m|--menu|menu)
          exec omarchy-theme menu
          ;;
        -n|--next|next)
          exec omarchy-theme next
          ;;
        -p|--prev|prev)
          exec omarchy-theme prev
          ;;
        *)
          exec omarchy-theme set "$@"
          ;;
      esac
    '';
  };

  barTogglePkg = pkgs.writeShellApplication {
    name = "omarchy-bar-toggle";
    runtimeInputs = with pkgs; [
      coreutils
      procps
      libnotify
      waybar
      quickshell
    ];
    text = builtins.readFile ./theme/omarchy-bar-toggle.sh;
  };

  omarchyFontPkg = pkgs.writeShellApplication {
    name = "omarchy-font";
    runtimeInputs = with pkgs; [
      coreutils
      gnugrep
      gnused
      gawk
      procps
      fontconfig
      rofi
      kitty
      quickshell
      libnotify
    ];
    text = builtins.readFile ./theme/omarchy-font.sh;
  };
in
{
  home.packages = [
    pkgs.matugen
    omarchyMatugenPkg
    omarchyThemePkg
    setThemePkg
    barTogglePkg
    omarchyFontPkg
  ];

  xdg.configFile =
    allThemeConfigFiles
    // {
      "matugen/config.toml".text = ''
        [config]
        reload_apps = false
        fallback_color = "#7aa2f7"
        source_color_index = 0

        [templates.omarchy]
        input_path = "~/.config/matugen/templates/quickshell-colors.json.tpl"
        output_path = "~/.cache/theme/matugen-raw.json"
        post_hook = "sh -c 'export PATH=\"$HOME/.local/bin:$PATH\"; [ \"''${OMARCHY_MATUGEN_HOOK:-0}\" = \"1\" ] || omarchy-matugen --apply-raw --no-notify'"
      '';
      "matugen/templates/quickshell-colors.json.tpl".source = ./theme/quickshell-colors.json.tpl;
    };

  # Ensure writable mutable color state files exist on first boot (never /nix/store symlinks!)
  home.activation.omarchyBootstrapMutableTheme = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p \
      "$HOME/.config/quickshell" \
      "$HOME/.cache/theme" \
      "$HOME/.config/current-theme" \
      "$HOME/.config/omarchy/current" \
      "$HOME/.config/btop/themes" \
      "$HOME/.config/kitty" \
      "$HOME/.config/foot"

    for mutable_target in \
      "$HOME/.config/quickshell/colors.json" \
      "$HOME/.cache/theme/colors.json" \
      "$HOME/.config/current-theme/colors.json" \
      "$HOME/.config/current-theme/rofi.rasi" \
      "$HOME/.config/current-theme/hyprland.conf" \
      "$HOME/.config/current-theme/waybar.css" \
      "$HOME/.config/current-theme/kitty.conf" \
      "$HOME/.config/omarchy/current/colors.json" \
      "$HOME/.config/btop/themes/current.theme" \
      "$HOME/.config/btop/themes/omarchy.theme" \
      "$HOME/.config/kitty/current-theme.conf" \
      "$HOME/.config/foot/current-theme.ini"; do
      if [ -L "$mutable_target" ]; then
        $DRY_RUN_CMD ${pkgs.coreutils}/bin/rm -f "$mutable_target"
      fi
    done

    # Mirror all 25 curated palettes into ~/.config/omarchy/themes/<slug>/ if absent
    if [ -d "$HOME/.config/themes" ]; then
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p "$HOME/.config/omarchy/themes"
      for td in "$HOME/.config/themes"/*; do
        [ -d "$td" ] || continue
        tslug="$(${pkgs.coreutils}/bin/basename "$td")"
        if [ ! -e "$HOME/.config/omarchy/themes/$tslug" ]; then
          $DRY_RUN_CMD ${pkgs.coreutils}/bin/ln -sfn "$td" "$HOME/.config/omarchy/themes/$tslug"
        fi
      done
    fi

    if [ ! -f "$HOME/.config/quickshell/colors.json" ] || [ ! -f "$HOME/.config/current-theme/hyprland.conf" ] || [ ! -f "$HOME/.config/current-theme/waybar.css" ]; then
      $DRY_RUN_CMD ${setThemePkg}/bin/set-theme --no-notify tokyo-night >/dev/null 2>&1 || true
    elif [ ! -f "$HOME/.cache/theme/colors.json" ]; then
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/cp -f "$HOME/.config/quickshell/colors.json" "$HOME/.cache/theme/colors.json"
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/chmod 0644 "$HOME/.cache/theme/colors.json"
    fi
  '';
}
