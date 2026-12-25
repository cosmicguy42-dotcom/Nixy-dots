import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import ".."

// Upstream Omarchy expandable tray drawer (matching group/tray-expander & shell/plugins/bar/widgets/Tray.qml):
// Shows crisp  chevron; hovering or clicking smoothly expands SystemTray icons + Tailscale mark.
Item {
    id: root

    property var parentBarWindow: null
    property bool hovered: false
    property bool pinned: false
    property int openMenusCount: 0

    readonly property bool drawerOpen: root.hovered || root.pinned || root.openMenusCount > 0
    readonly property int trayCount: SystemTray.items.values.length
    readonly property real targetDrawerWidth: trayInnerRow.implicitWidth

    property real revealProgress: 0

    onDrawerOpenChanged: {
        revealAnim.stop();
        revealAnim.to = root.drawerOpen ? 1.0 : 0.0;
        revealAnim.duration = root.drawerOpen ? 200 : 140;
        revealAnim.start();
    }

    NumberAnimation {
        id: revealAnim
        target: root
        property: "revealProgress"
        easing.type: Easing.OutCubic
    }

    readonly property real currentDrawerWidth: Math.round(root.targetDrawerWidth * root.revealProgress)

    implicitHeight: Theme.barHeight
    implicitWidth: chevronBtn.width + root.currentDrawerWidth

    HoverHandler {
        onHoveredChanged: root.hovered = hovered
    }

    // Expandable chevron button ( collapsed,  when pinned open)
    BarIconButton {
        id: chevronBtn
        x: 0
        y: 0
        text: root.pinned ? "\uf054" : "\uf053"
        paintedSize: 10
        parentBarWindow: root.parentBarWindow
        tooltipText: root.drawerOpen ? "" : ("System Tray (" + root.trayCount + ")"
            + (Services.tailscaleRunning ? ("\nTailscale: " + Services.tailscaleIp) : "")
            + "\nHover to expand · Click to pin")
        onLeftClicked: root.pinned = !root.pinned
        onRightClicked: Services.openThemeMenu()
    }

    // Clipped drawer sliding open beside the chevron
    Item {
        id: drawerClip
        x: chevronBtn.width
        y: 0
        width: root.currentDrawerWidth
        height: Theme.barHeight
        clip: true

        Row {
            id: trayInnerRow
            height: Theme.barHeight
            spacing: 0

            // Official Omarchy 3x3 dot-grid Tailscale status mark
            TailscaleMark {
                parentBarWindow: root.parentBarWindow
            }

            // Active StatusNotifierItem tray icons
            Repeater {
                model: SystemTray.items

                delegate: Item {
                    id: traySlot
                    width: Theme.iconSlot
                    height: Theme.barHeight

                    readonly property string itemTip: {
                        const t = modelData.tooltipTitle || modelData.title || modelData.id || "";
                        const desc = modelData.tooltipDescription || "";
                        return desc !== "" ? (t + "\n" + desc) : t;
                    }

                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: 14
                        width: 14
                        height: 14
                        mipmap: true
                        asynchronous: true
                        source: modelData.icon || ""
                        scale: slotMouse.pressed ? 0.9 : 1.0
                    }

                    QsMenuAnchor {
                        id: trayMenu
                        menu: modelData.menu
                        anchor.window: root.parentBarWindow
                        anchor.item: traySlot
                        anchor.edges: Edges.Bottom
                        anchor.gravity: Edges.Bottom
                        anchor.margins.top: 6

                        onVisibleChanged: {
                            if (visible) root.openMenusCount += 1;
                            else root.openMenusCount = Math.max(0, root.openMenusCount - 1);
                        }
                    }

                    MouseArea {
                        id: slotMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor

                        onClicked: function(mouse) {
                            if (mouse.button === Qt.LeftButton) {
                                if (modelData.onlyMenu && modelData.hasMenu && root.parentBarWindow) {
                                    if (trayMenu.visible) trayMenu.close();
                                    else trayMenu.open();
                                } else {
                                    modelData.activate();
                                }
                            } else if (mouse.button === Qt.RightButton) {
                                if (modelData.hasMenu && root.parentBarWindow) {
                                    if (trayMenu.visible) trayMenu.close();
                                    else trayMenu.open();
                                } else {
                                    modelData.secondaryActivate();
                                }
                            } else if (mouse.button === Qt.MiddleButton) {
                                modelData.secondaryActivate();
                            }
                        }

                        onWheel: function(wheel) {
                            if (wheel.angleDelta.y !== 0) {
                                modelData.scroll(wheel.angleDelta.y, false);
                            }
                        }
                    }

                    TooltipPopup {
                        barWindow: root.parentBarWindow
                        targetItem: traySlot
                        text: traySlot.itemTip
                        shown: traySlot.itemTip !== "" && slotMouse.containsMouse && !slotMouse.pressed && !trayMenu.visible
                    }
                }
            }
        }
    }
}
