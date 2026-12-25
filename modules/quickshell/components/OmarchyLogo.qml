import QtQuick
import ".."

// Top-left NixOS snowflake logo (\uf313 nf-linux-nixos via JetBrainsMono Nerd Font)
BarIconButton {
    id: root

    text: "\uf313"
    fontFamily: Theme.fontFamily
    paintedSize: 13
    iconColor: Theme.accent

    tooltipText: " NixOS Control Hub · " + Theme.displayName
        + "\nLeft-click: Control Menu (Super+Space)"
        + "\nRight-click: Theme Switcher"
        + "\nMiddle-click: Wallpaper Switcher"

    onLeftClicked: Services.openControlMenu()
    onRightClicked: Services.openThemeMenu()
    onMiddleClicked: Services.openWallpaperMenu()
}
