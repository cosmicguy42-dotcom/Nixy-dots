import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import ".."

Item {
    id: root
    property var parentBarWindow: null
    property bool hovered: false; property bool pinned: false
    property int openMenusCount: 0; property real revealProgress: 0

    readonly property bool drawerOpen: root.hovered || root.pinned || root.openMenusCount > 0
    readonly property int trayCount: SystemTray.items.values.length
    readonly property real currentDrawerWidth: Math.round(trayInnerRow.implicitWidth * root.revealProgress)

    onDrawerOpenChanged: { revealAnim.stop(); revealAnim.to = root.drawerOpen ? 1.0 : 0.0; revealAnim.duration = root.drawerOpen ? 200 : 140; revealAnim.start(); }
    NumberAnimation { id: revealAnim; target: root; property: "revealProgress"; easing.type: Easing.OutCubic }

    implicitHeight: Theme.barHeight; implicitWidth: chevronBtn.width + root.currentDrawerWidth
    HoverHandler { onHoveredChanged: root.hovered = hovered }

    BarIconButton {
        id: chevronBtn
        text: root.pinned ? "\uf054" : "\uf053"; paintedSize: 10; parentBarWindow: root.parentBarWindow
        tooltipText: root.drawerOpen ? "" : ("System Tray (" + root.trayCount + ")" + (Services.tailscaleRunning ? ("\nTailscale: " + Services.tailscaleIp) : "") + "\nHover to expand · Click to pin")
        onLeftClicked: root.pinned = !root.pinned; onRightClicked: Services.openThemeMenu()
    }

    Item {
        x: chevronBtn.width; width: root.currentDrawerWidth; height: Theme.barHeight; clip: true
        Row {
            id: trayInnerRow; height: Theme.barHeight; spacing: 0
            TailscaleMark { parentBarWindow: root.parentBarWindow }
            Repeater {
                model: SystemTray.items
                delegate: Item {
                    id: traySlot; width: Theme.iconSlot; height: Theme.barHeight
                    readonly property string itemTip: { const t = modelData.tooltipTitle || modelData.title || modelData.id || "", d = modelData.tooltipDescription || ""; return d !== "" ? (t + "\n" + d) : t; }
                    IconImage { anchors.centerIn: parent; implicitSize: 14; width: 14; height: 14; mipmap: true; asynchronous: true; source: modelData.icon || ""; scale: slotMouse.pressed ? 0.9 : 1.0 }
                    QsMenuAnchor { id: trayMenu; menu: modelData.menu; anchor { window: root.parentBarWindow; item: traySlot; edges: Edges.Bottom; gravity: Edges.Bottom; margins.top: 6 } onVisibleChanged: root.openMenusCount = visible ? root.openMenusCount + 1 : Math.max(0, root.openMenusCount - 1) }
                    MouseArea {
                        id: slotMouse; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton; cursorShape: Qt.PointingHandCursor
                        onClicked: function(m) {
                            if (m.button === Qt.LeftButton) { if (modelData.onlyMenu && modelData.hasMenu && root.parentBarWindow) { if (trayMenu.visible) trayMenu.close(); else trayMenu.open(); } else modelData.activate(); }
                            else if (m.button === Qt.RightButton) { if (modelData.hasMenu && root.parentBarWindow) { if (trayMenu.visible) trayMenu.close(); else trayMenu.open(); } else modelData.secondaryActivate(); }
                            else modelData.secondaryActivate();
                        }
                        onWheel: function(w) { if (w.angleDelta.y !== 0) modelData.scroll(w.angleDelta.y, false); }
                    }
                    TooltipPopup { barWindow: root.parentBarWindow; targetItem: traySlot; text: traySlot.itemTip; shown: traySlot.itemTip !== "" && slotMouse.containsMouse && !slotMouse.pressed && !trayMenu.visible }
                }
            }
        }
    }
}
