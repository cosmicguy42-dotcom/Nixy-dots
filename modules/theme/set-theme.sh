export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# set-theme — Shared Omarchy Theme Setter Bridge
# Syncs ~/.config/current-theme/ + ~/.config/omarchy/current/ and reloads apps/WMs.
# ==============================================================================

case "${1:-}" in
  ""|-h|--help)
    echo "Usage: set-theme <theme-name> | --list | --current"
    echo "Available themes:"
    omarchy-theme list --verbose
    exit 0
    ;;
  -l|--list|list)
    shift
    exec omarchy-theme list "$@"
    ;;
  -c|--current|current)
    shift
    exec omarchy-theme current "$@"
    ;;
  *)
    exec omarchy-theme set "$@"
    ;;
esac
