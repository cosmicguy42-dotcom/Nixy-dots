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
      [ -n "''${WAYLAND_DISPLAY:-}" ] && [ -S "$runtime_dir/$WAYLAND_DISPLAY" ] && exec wl-copy >/dev/null 2>&1
      export DISPLAY="''${DISPLAY:-:0}"
      if [ -z "''${XAUTHORITY:-}" ] || [ ! -r "''${XAUTHORITY:-}" ]; then
        for cand in "$runtime_dir"/xauth_*; do [ -r "$cand" ] && { export XAUTHORITY="$cand"; break; }; done
      fi
      exec xclip -in -selection clipboard >/dev/null 2>&1
    '';
  };

  defaultKittyConf = pkgs.writeText "omarchy-kitty.conf" "font_family JetBrainsMono Nerd Font\nfont_size 12.0\ndisable_ligatures always\nwindow_padding_width 4\nwindow_margin_width 0\nhide_window_decorations yes\nbackground_opacity 1.0\nconfirm_os_window_close 0\ncursor_shape block\ncursor_blink_interval 0.5\ncursor_trail 1\nshell_integration no-cursor\nallow_remote_control socket-only\nlisten_on unix:/tmp/kitty-omarchy\ninclude current-theme.conf\n";
  defaultFootIni = pkgs.writeText "omarchy-foot.ini" "[main]\nfont=JetBrainsMono Nerd Font:size=12, Symbols Nerd Font Mono:size=12\npad=4x4\ninclude=~/.config/foot/current-theme.ini\n[scrollback]\nlines=10000\n[cursor]\nblink=no\n";
  defaultBtopConf = pkgs.writeText "omarchy-btop.conf" "color_theme = \"current\"\ntheme_background = true\ntruecolor = true\nvim_keys = true\nrounded_corners = false\ngraph_symbol = \"braille\"\nshown_boxes = \"cpu mem net proc\"\nupdate_ms = 2000\nproc_sorting = \"cpu lazy\"\nproc_gradient = true\nsave_config_on_exit = true\n";
  defaultTmuxConf = pkgs.writeText "omarchy-tmux.conf" ''
    unbind C-b; unbind C-Space; set -g prefix M-d; bind M-d send-prefix
    set -g status-position top; set -g mouse on; set -g allow-passthrough on
    bind b previous-window; bind n next-window
    bind r source-file ~/.config/tmux/tmux.conf \; display-message "tmux config reloaded"
    set -s extended-keys always; set -s extended-keys-format csi-u; set -as terminal-features 'xterm*:extkeys'; set -as terminal-features 'foot*:extkeys'
    set -g default-terminal "tmux-256color"; set -as terminal-features 'xterm*:RGB'; set -as terminal-features 'kitty*:RGB'; set -as terminal-features 'foot*:RGB'
    set -g @catppuccin_flavor "mocha"; set -g @catppuccin_window_status_style "slanted"
    set -g @catppuccin_window_text " #{pane_current_command}"; set -g @catppuccin_window_current_text " #{pane_current_command}"
    run ~/.config/tmux/plugins/catppuccin/tmux/catppuccin.tmux
    set -g status-left ""; set -g status-right-length 100; set -g status-right "#{E:@catppuccin_status_application}#{E:@catppuccin_status_session}"
    set -g set-clipboard on; set -g mode-keys vi; set -s copy-command "tmux-clip"
    bind -T copy-mode-vi v send-keys -X begin-selection; bind -T copy-mode-vi y send-keys -X copy-pipe-and-cancel "tmux-clip"
    bind -T copy-mode-vi Enter send-keys -X copy-pipe-and-cancel "tmux-clip"; bind -T copy-mode-vi MouseDragEnd1Pane send-keys -X copy-pipe-and-cancel "tmux-clip"
  '';
in
{
  home.packages = [
    tmuxClipPkg
  ];

  home.file.".XCompose".text = "include \"%L\"\n<Multi_key> <minus> <minus> <minus> : \"—\" U2014\n<Multi_key> <minus> <minus> <period> : \"–\" U2013\n<Multi_key> <period> <period> : \"…\" U2026\n<Multi_key> <minus> <greater> : \"→\" U2192\n<Multi_key> <less> <minus> : \"←\" U2190\n<Multi_key> <equal> <greater> : \"⇒\" U21D2\n<Multi_key> <less> <equal> : \"≤\" U2264\n<Multi_key> <greater> <equal> : \"≥\" U2265\n<Multi_key> <exclam> <equal> : \"≠\" U2260\n<Multi_key> <o> <o> : \"°\" U00B0\n<Multi_key> <c> <m> : \"✓\" U2713\n<Multi_key> <x> <m> : \"✗\" U2717\n";

  xdg.configFile = {
    "tmux/plugins/catppuccin/tmux".source = "${pkgs.tmuxPlugins.catppuccin}/share/tmux-plugins/catppuccin";
    "starship.toml".source = (pkgs.formats.toml { }).generate "starship.toml" {
      add_newline = true;
      command_timeout = 1000;
      format = "$os$directory$git_branch$git_status$nix_shell$character";
      character = { success_symbol = "[❯](bold blue)"; error_symbol = "[❯](bold red)"; vimcmd_symbol = "[❮](bold green)"; };
      os = { disabled = false; format = "[$symbol](bold cyan)"; symbols = { NixOS = " "; Linux = ""; }; };
      cmd_duration.disabled = true;
      time.disabled = true;
      directory = { style = "bold cyan"; truncate_to_repo = false; truncation_length = 4; truncation_symbol = "…/"; read_only = " 󰌾"; };
      git_branch = { symbol = " "; style = "bold purple"; format = "[$symbol$branch(:$remote_branch)]($style) "; truncation_length = 20; };
      git_status = { style = "bold yellow"; format = "([$all_status$ahead_behind]($style) )"; };
      nix_shell = { symbol = " "; style = "bold blue"; format = "via [$symbol$state]($style) "; impure_msg = "dev"; pure_msg = "pure"; };
    };
    "fastfetch/config.jsonc".text = builtins.toJSON { logo = { source = "nixos_small"; padding = { top = 1; right = 3; }; }; modules = [ "title" "separator" "os" "kernel" "uptime" "packages" "wm" "terminal" "cpu" "memory" "break" "colors" ]; };
    "lazygit/config.yml".source = (pkgs.formats.yaml { }).generate "lazygit.yml" { gui = { nerdFontsVersion = "3"; border = "single"; showFileTree = true; showBottomLine = false; showCommandLog = false; }; disableStartupPopups = true; notARepository = "skip"; promptToReturnFromSubprocess = false; };
    "dunst/dunstrc".text = "[global]\nmonitor = 0\nfollow = mouse\nwidth = (280, 380)\nheight = (0, 220)\norigin = top-right\noffset = (12, 38)\nnotification_limit = 5\nprogress_bar = true\nprogress_bar_height = 8\nprogress_bar_frame_width = 1\nprogress_bar_corner_radius = 0\npadding = 10\nhorizontal_padding = 12\ntext_icon_padding = 12\nframe_width = 2\ngap_size = 6\nseparator_color = frame\nfont = JetBrainsMono Nerd Font 10\nline_height = 2\nmarkup = full\nformat = \"<b>%s</b>\\n%b\"\nstack_duplicates = true\nenable_recursive_icon_lookup = true\nicon_theme = \"Papirus-Dark, Adwaita\"\nicon_position = left\nmin_icon_size = 24\nmax_icon_size = 48\nicon_corner_radius = 0\ncorner_radius = 0\nmouse_left_click = close_current\nmouse_middle_click = do_action, close_current\nmouse_right_click = close_all\n[urgency_low]\nbackground = \"#1a1b26\"\nforeground = \"#a9b1d6\"\nframe_color = \"#3b4261\"\nhighlight = \"#7aa2f7\"\ntimeout = 4\n[urgency_normal]\nbackground = \"#1a1b26\"\nforeground = \"#c0caf5\"\nframe_color = \"#7aa2f7\"\nhighlight = \"#7aa2f7\"\ntimeout = 6\n[urgency_critical]\nbackground = \"#24283b\"\nforeground = \"#c0caf5\"\nframe_color = \"#f7768e\"\nhighlight = \"#f7768e\"\ntimeout = 0\n";
  };

  home.activation.omarchySeedTerminalConfigs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p "$HOME/.config/kitty" "$HOME/.config/foot" "$HOME/.config/btop" "$HOME/.config/tmux"
    [ -f "$HOME/.config/kitty/kitty.conf" ] || { $DRY_RUN_CMD ${pkgs.coreutils}/bin/cp "${defaultKittyConf}" "$HOME/.config/kitty/kitty.conf"; $DRY_RUN_CMD ${pkgs.coreutils}/bin/chmod 0644 "$HOME/.config/kitty/kitty.conf"; }
    [ -f "$HOME/.config/foot/foot.ini" ] || { $DRY_RUN_CMD ${pkgs.coreutils}/bin/cp "${defaultFootIni}" "$HOME/.config/foot/foot.ini"; $DRY_RUN_CMD ${pkgs.coreutils}/bin/chmod 0644 "$HOME/.config/foot/foot.ini"; }
    [ -f "$HOME/.config/btop/btop.conf" ] || { $DRY_RUN_CMD ${pkgs.coreutils}/bin/cp "${defaultBtopConf}" "$HOME/.config/btop/btop.conf"; $DRY_RUN_CMD ${pkgs.coreutils}/bin/chmod 0644 "$HOME/.config/btop/btop.conf"; }
    [ -f "$HOME/.config/tmux/tmux.conf" ] || { $DRY_RUN_CMD ${pkgs.coreutils}/bin/cp "${defaultTmuxConf}" "$HOME/.config/tmux/tmux.conf"; $DRY_RUN_CMD ${pkgs.coreutils}/bin/chmod 0644 "$HOME/.config/tmux/tmux.conf"; }
  '';
}
