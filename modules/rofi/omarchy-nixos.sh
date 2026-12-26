export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-nixos — Idiomatic NixOS System Operations in Floating TUI Terminal
# Supports: rebuild | update | rollback | gc | generations | menu
# ==============================================================================

HUB_RASI="$HOME/.config/rofi/omarchy-hub.rasi"

resolve_flake_dir() {
  if [ -f "$HOME/.dotfiles/flake.nix" ]; then
    printf '%s\n' "$HOME/.dotfiles"
  elif [ -f "$HOME/nixy_dots/flake.nix" ]; then
    printf '%s\n' "$HOME/nixy_dots"
  else
    printf '%s\n' "$HOME/.dotfiles"
  fi
}

run_in_tui() {
  local title="$1"
  local shell_cmd="$2"
  nohup kitty --class floating-tui -T "  NixOS — ${title}" sh -c "
    printf '\033[1;34m╭──────────────────────────────────────────────────────────╮\033[0m\n'
    printf '\033[1;34m│\033[0m  \033[1;36m  NixOS\033[0m · %-43s \033[1;34m│\033[0m\n' '${title}'
    printf '\033[1;34m╰──────────────────────────────────────────────────────────╯\033[0m\n\n'
    if ${shell_cmd}; then
      printf '\n\033[1;32m✓ Completed successfully.\033[0m\n'
    else
      printf '\n\033[1;31m✗ Command exited with an error.\033[0m\n'
    fi
    printf '\033[2mPress Enter or q to close...\033[0m'
    IFS= read -r _
  " >/dev/null 2>&1 &
}

FLAKE_DIR="$(resolve_flake_dir)"

case "${1:-menu}" in
  rebuild|switch)
    run_in_tui "Rebuild Switch" "sudo nixos-rebuild switch --flake \"${FLAKE_DIR}#nixos\""
    ;;
  update|upgrade)
    run_in_tui "Flake Update & Switch" "nix flake update --flake \"${FLAKE_DIR}\" && sudo nixos-rebuild switch --flake \"${FLAKE_DIR}#nixos\""
    ;;
  rollback)
    run_in_tui "Rollback Generation" "sudo nixos-rebuild switch --rollback"
    ;;
  gc|clean)
    run_in_tui "Garbage Collect" "nix-collect-garbage -d"
    ;;
  generations|list)
    run_in_tui "System Generations" "nixos-rebuild list-generations"
    ;;
  menu)
    from_hub=0
    [ "${2:-}" = "--from-hub" ] && from_hub=1
    if [ "$from_hub" -eq 0 ] && pgrep -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then
      pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1 || true
      exit 0
    fi
    args=(
      -dmenu -i -no-custom -p "  NixOS"
      -kb-move-char-back "Control+b"
      -kb-move-char-forward "Control+f"
      -kb-accept-entry "Return,KP_Enter,Right"
      -kb-custom-1 "Left"
    )
    [ -f "$HUB_RASI" ] && args+=(-theme "$HUB_RASI")
    rc=0
    choice="$(printf '%s\n' \
      "  Rebuild Switch" \
      "󰚰  Update Flake & Switch" \
      "󰕌  Rollback Generation" \
      "󰃢  Garbage Collect" \
      "󰋚  List Generations" | rofi "${args[@]}")" || rc=$?
    if [ "$rc" -eq 10 ]; then
      [ "$from_hub" -eq 1 ] && exit 10
      exit 0
    elif [ "$rc" -ne 0 ]; then
      exit 0
    fi
    case "$choice" in
      *"Rebuild"*)     exec "$0" rebuild ;;
      *"Update"*)      exec "$0" update ;;
      *"Rollback"*)    exec "$0" rollback ;;
      *"Garbage"*)     exec "$0" gc ;;
      *"Generations"*) exec "$0" generations ;;
    esac
    ;;
  *)
    echo "Usage: omarchy-nixos {rebuild|update|rollback|gc|generations|menu}" >&2
    exit 1
    ;;
esac
