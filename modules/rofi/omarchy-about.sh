export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-about — Floating NixOS System Overview Window (fastfetch)
# ==============================================================================

exec omarchy-launch-or-focus "About NixOS" \
  kitty --class floating-tui -T "About NixOS" sh -c '
    clear
    echo ""
    if command -v fastfetch >/dev/null 2>&1; then
      fastfetch
    else
      uname -a
    fi
    printf "\n  \033[2mPress Enter to close...\033[0m"
    IFS= read -r _
  '
