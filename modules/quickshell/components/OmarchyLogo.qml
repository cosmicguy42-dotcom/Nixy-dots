import QtQuick
import ".."

BarIconButton {
    text: "\uf313"
    paintedSize: 13
    iconColor: Theme.accent
    tooltipText: " NixOS Control Hub · " + Theme.displayName + "\nLeft-click: Control Menu (Super+Space)\nRight-click: Theme Switcher\nMiddle-click: Wallpaper Switcher"
    onLeftClicked: Services.openControlMenu()
    onRightClicked: Services.openThemeMenu()
    onMiddleClicked: Services.openWallpaperMenu()
}
