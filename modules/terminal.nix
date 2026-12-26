# ==============================================================================
# Module: modules/terminal.nix
# Terminal-first Omarchy suite: Kitty (dynamic theme include + remote socket),
# Foot (dynamic theme include), Yazi, Dunst (0px sharp notifications), Starship
# (` ` NixOS prompt), Fastfetch (`nixos_small`), Lazygit (`border: single`),
# Btop (`rounded_corners = false`, `color_theme = "current"`), `.XCompose`, and
# Tmux (`M-d` prefix + Catppuccin + Wayland/X11 clipboard integration).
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
      uid="$(id -u)"
      runtime_dir="''${XDG_RUNTIME_DIR:-/run/user/$uid}"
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

  defaultKittyConf = pkgs.writeText "omarchy-kitty.conf" ''
    font_family      JetBrainsMono Nerd Font
    font_size        12.0
    disable_ligatures always

    window_padding_width 4
    window_margin_width  0
    hide_window_decorations yes
    background_opacity 1.0
    confirm_os_window_close 0

    cursor_shape block
    cursor_blink_interval 0.5
    cursor_trail 1
    shell_integration no-cursor

    allow_remote_control socket-only
    listen_on unix:/tmp/kitty-omarchy

    include current-theme.conf
  '';

  defaultFootIni = pkgs.writeText "omarchy-foot.ini" ''
    [main]
    font=JetBrainsMono Nerd Font:size=12, Symbols Nerd Font Mono:size=12
    pad=4x4
    include=~/.config/foot/current-theme.ini

    [scrollback]
    lines=10000

    [cursor]
    blink=no
  '';

  defaultBtopConf = pkgs.writeText "omarchy-btop.conf" ''
    color_theme = "current"
    theme_background = true
    truecolor = true
    vim_keys = true
    rounded_corners = false
    graph_symbol = "braille"
    shown_boxes = "cpu mem net proc"
    update_ms = 2000
    proc_sorting = "cpu lazy"
    proc_gradient = true
    save_config_on_exit = true
  '';

  defaultTmuxConf = pkgs.writeText "omarchy-tmux.conf" ''
    # Allow graphics passthrough (e.g., Kitty image protocol for fastfetch)
    set -g allow-passthrough on

    # Set leader (prefix) to Alt+d
    unbind C-b
    unbind C-Space
    set -g prefix M-d
    bind M-d send-prefix

    # Window navigation: leader+b -> backward (previous), leader+n -> forward (next)
    bind b previous-window
    bind n next-window

    # Enable extended keys (CSI u)
    set -s extended-keys always
    set -s extended-keys-format csi-u
    set -as terminal-features 'xterm*:extkeys'
    set -as terminal-features 'foot*:extkeys'

    # Enable 256-color and true color support
    set -g default-terminal "tmux-256color"
    set -as terminal-features 'xterm*:RGB'

    # Catppuccin tmux theme
    set -g @catppuccin_flavor "mocha"
    set -g @catppuccin_window_status_style "rounded"
    run-shell "${pkgs.tmuxPlugins.catppuccin}/share/tmux-plugins/catppuccin/catppuccin.tmux"

    # Status line
    set -g status-right-length 100
    set -g status-left-length 100
    set -g status-left ""
    set -g status-right "#{E:@catppuccin_status_application}"
    set -ag status-right "#{E:@catppuccin_status_session}"

    # Clipboard integration (Wayland wl-copy + X11 xclip)
    set -g mouse on
    set -g set-clipboard on
    set -g mode-keys vi
    set -s copy-command "tmux-clip"

    bind -T copy-mode-vi v send-keys -X begin-selection
    bind -T copy-mode-vi y send-keys -X copy-pipe-and-cancel "tmux-clip"
    bind -T copy-mode-vi Enter send-keys -X copy-pipe-and-cancel "tmux-clip"
    bind -T copy-mode-vi MouseDragEnd1Pane send-keys -X copy-pipe-and-cancel "tmux-clip"
    bind -T copy-mode MouseDragEnd1Pane send-keys -X copy-pipe-and-cancel "tmux-clip"
    bind -T copy-mode M-w send-keys -X copy-pipe-and-cancel "tmux-clip"
  '';
in
{
  home.packages = with pkgs; [
    kitty
    foot
    yazi
    tmux
    dash
    tmuxClipPkg
  ];

  home.file.".XCompose".text = ''
    include "%L"

    # Omarchy Typography & Developer Compose Sequences (<Multi_key>)
    <Multi_key> <minus> <minus> <minus> : "—"   U2014 # Em dash
    <Multi_key> <minus> <minus> <period> : "–"  U2013 # En dash
    <Multi_key> <period> <period> : "…"         U2026 # Ellipsis
    <Multi_key> <minus> <greater> : "→"         U2192 # Right arrow
    <Multi_key> <less> <minus> : "←"            U2190 # Left arrow
    <Multi_key> <equal> <greater> : "⇒"         U21D2 # Double right arrow
    <Multi_key> <less> <equal> : "≤"            U2264 # Less than or equal
    <Multi_key> <greater> <equal> : "≥"         U2265 # Greater than or equal
    <Multi_key> <exclam> <equal> : "≠"          U2260 # Not equal
    <Multi_key> <o> <o> : "°"                   U00B0 # Degree symbol
    <Multi_key> <c> <m> : "✓"                   U2713 # Check mark
    <Multi_key> <x> <m> : "✗"                   U2717 # Ballot X
  '';

  xdg.configFile = {
    "starship.toml".text = ''
      add_newline = true
      command_timeout = 1000
      format = "$os$directory$git_branch$git_status$nix_shell$character"

      [character]
      success_symbol = "[❯](bold blue)"
      error_symbol = "[❯](bold red)"
      vimcmd_symbol = "[❮](bold green)"

      [os]
      disabled = false
      format = "[$symbol](bold cyan)"

      [os.symbols]
      NixOS = " "
      Linux = ""
      Arch = ""
      Ubuntu = ""
      Debian = ""
      Fedora = ""
      Macos = ""
      Windows = ""
      Unknown = ""

      [cmd_duration]
      disabled = true

      [time]
      disabled = true

      [directory]
      style = "bold cyan"
      truncate_to_repo = false
      truncation_length = 4
      truncation_symbol = "…/"
      read_only = " 󰌾"

      [git_branch]
      symbol = " "
      style = "bold purple"
      format = "[$symbol$branch(:$remote_branch)]($style) "
      truncation_length = 20
      truncation_symbol = "…"

      [git_status]
      style = "bold yellow"
      format = "([$all_status$ahead_behind]($style) )"
      conflicted = "="
      ahead = "⇡"
      behind = "⇣"
      diverged = "⇕"
      untracked = "?"
      stashed = "$"
      modified = "!"
      staged = "+"
      renamed = "»"
      deleted = "✘"

      [nix_shell]
      symbol = " "
      style = "bold blue"
      format = "via [$symbol$state]($style) "
      impure_msg = "dev"
      pure_msg = "pure"
    '';

    "fastfetch/config.jsonc".text = ''
      {
        "$schema": "https://github.com/fastfetch-cli/fastfetch/raw/dev/doc/json_schema.json",
        "logo": {
          "source": "nixos_small",
          "padding": {
            "top": 1,
            "right": 3
          }
        },
        "modules": [
          "title",
          "separator",
          "os",
          "kernel",
          "uptime",
          "packages",
          "wm",
          "terminal",
          "cpu",
          "memory",
          "break",
          "colors"
        ]
      }
    '';

    "lazygit/config.yml".text = ''
      gui:
        nerdFontsVersion: "3"
        border: single
        showFileTree: true
        showBottomLine: false
        showCommandLog: false
        theme:
          activeBorderColor:
            - blue
            - bold
          inactiveBorderColor:
            - default
          selectedLineBgColor:
            - reverse
      git:
        pagers:
          - colorArg: always
            useConfig: true
      disableStartupPopups: true
      notARepository: skip
      promptToReturnFromSubprocess: false
    '';

    "dunst/dunstrc".text = ''
      [global]
          monitor = 0
          follow = mouse
          width = (280, 380)
          height = (0, 220)
          origin = top-right
          offset = (12, 38)
          scale = 0
          notification_limit = 5

          progress_bar = true
          progress_bar_height = 8
          progress_bar_frame_width = 1
          progress_bar_min_width = 160
          progress_bar_max_width = 340
          progress_bar_corner_radius = 0

          indicate_hidden = yes
          transparency = 0
          separator_height = 1
          padding = 10
          horizontal_padding = 12
          text_icon_padding = 12
          frame_width = 2
          gap_size = 6
          separator_color = frame
          sort = yes

          font = JetBrainsMono Nerd Font 10
          line_height = 2
          markup = full
          format = "<b>%s</b>\n%b"
          alignment = left
          vertical_alignment = center
          show_age_threshold = 60
          ellipsize = middle
          ignore_newline = no
          stack_duplicates = true
          hide_duplicate_count = false
          show_indicators = yes

          enable_recursive_icon_lookup = true
          icon_theme = "Papirus-Dark, Adwaita"
          icon_position = left
          min_icon_size = 24
          max_icon_size = 48
          icon_corner_radius = 0

          sticky_history = yes
          history_length = 30
          always_run_script = true
          title = Dunst
          class = Dunst
          corner_radius = 0
          ignore_dbusclose = false

          mouse_left_click = close_current
          mouse_middle_click = do_action, close_current
          mouse_right_click = close_all

      [urgency_low]
          background = "#1a1b26"
          foreground = "#a9b1d6"
          frame_color = "#3b4261"
          highlight = "#7aa2f7"
          timeout = 4

      [urgency_normal]
          background = "#1a1b26"
          foreground = "#c0caf5"
          frame_color = "#7aa2f7"
          highlight = "#7aa2f7"
          timeout = 6

      [urgency_critical]
          background = "#24283b"
          foreground = "#c0caf5"
          frame_color = "#f7768e"
          highlight = "#f7768e"
          timeout = 0
    '';
  };

  # Seed writable terminal & TUI configs so runtime tools (`omarchy-font`, `btop`, user `tmux`)
  # can modify them freely without colliding with read-only /nix/store symlinks.
  home.activation.omarchySeedTerminalConfigs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p \
      "$HOME/.config/kitty" \
      "$HOME/.config/foot" \
      "$HOME/.config/btop" \
      "$HOME/.config/tmux"

    if [ ! -f "$HOME/.config/kitty/kitty.conf" ]; then
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/cp "${defaultKittyConf}" "$HOME/.config/kitty/kitty.conf"
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/chmod 0644 "$HOME/.config/kitty/kitty.conf"
    fi

    if [ ! -f "$HOME/.config/foot/foot.ini" ]; then
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/cp "${defaultFootIni}" "$HOME/.config/foot/foot.ini"
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/chmod 0644 "$HOME/.config/foot/foot.ini"
    fi

    if [ ! -f "$HOME/.config/btop/btop.conf" ]; then
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/cp "${defaultBtopConf}" "$HOME/.config/btop/btop.conf"
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/chmod 0644 "$HOME/.config/btop/btop.conf"
    fi

    if [ ! -f "$HOME/.config/tmux/tmux.conf" ]; then
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/cp "${defaultTmuxConf}" "$HOME/.config/tmux/tmux.conf"
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/chmod 0644 "$HOME/.config/tmux/tmux.conf"
    fi
  '';
}
