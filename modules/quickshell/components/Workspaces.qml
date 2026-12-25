import QtQuick
import ".."

// Upstream Omarchy Workspaces (shell/plugins/bar/widgets/Workspaces.qml & classic format-icons):
// - Persistent slots 1..5 shown as numbers when inactive, plus 6..10 as  when occupied/urgent
// - Active workspace shown as 󱓻
// - Empty inactive workspaces at opacity 0.5, occupied/active at opacity 1.0, urgent in Theme.urgent
Item {
    id: root

    required property string screenName
    property var parentBarWindow: null

    readonly property var workspaces: Services.visibleWorkspacesForScreen(root.screenName)
    property real wheelAccum: 0

    implicitHeight: Theme.barHeight
    implicitWidth: wsRow.implicitWidth + 2

    WheelHandler {
        onWheel: function(event) {
            root.wheelAccum += event.angleDelta.y;
            if (Math.abs(root.wheelAccum) >= 120) {
                const step = root.wheelAccum > 0 ? -1 : 1;
                root.wheelAccum = 0;
                Services.stepWorkspace(root.screenName, step);
            }
        }
    }

    Row {
        id: wsRow
        height: parent.height
        spacing: 1

        Repeater {
            model: root.workspaces

            delegate: Item {
                id: slotItem

                readonly property bool isActive: Boolean(modelData.is_active)
                readonly property bool isUrgent: Boolean(modelData.is_urgent)
                readonly property bool isOccupied: Number(modelData.client_count || 0) > 0
                readonly property int wsIndex: Number(modelData.index || 1)
                readonly property bool useIconGlyph: isActive || wsIndex > 5
                readonly property string iconText: isActive ? "󱓻" : ""
                readonly property color fgColor: isUrgent ? Theme.urgent : (isActive ? Theme.accent : Theme.fg)

                width: 20
                height: Theme.barHeight
                opacity: (isActive || isUrgent || isOccupied) ? 1.0 : (slotMouse.containsMouse ? 0.8 : 0.5)

                Behavior on opacity {
                    NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                }

                property real pressScale: slotMouse.pressed ? 0.9 : 1.0
                Behavior on pressScale {
                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                }

                // Number label for inactive persistent slots 1..5
                Text {
                    id: numLabel
                    visible: !slotItem.useIconGlyph
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: (numMetrics.descent - numMetrics.ascent + numMetrics.tightBoundingRect("0").height) / 2
                    textFormat: Text.PlainText
                    text: String(slotItem.wsIndex)
                    color: slotItem.fgColor
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    renderType: Text.NativeRendering
                    scale: slotItem.pressScale

                    Behavior on color {
                        ColorAnimation { duration: Theme.colorFadeDuration; easing.type: Easing.OutCubic }
                    }
                }

                FontMetrics {
                    id: numMetrics
                    font: numLabel.font
                }

                // Optical glyph for active workspace (󱓻) or higher occupied slots 6..10 ()
                OpticalGlyph {
                    visible: slotItem.useIconGlyph
                    width: Theme.iconCanvas
                    height: Theme.iconCanvas
                    anchors.centerIn: parent
                    scale: slotItem.pressScale
                    text: slotItem.iconText
                    fontFamily: Theme.fontFamily
                    fontSize: Theme.iconFont
                    paintedSize: slotItem.isActive ? Theme.iconSize : 10
                    color: slotItem.fgColor
                }

                MouseArea {
                    id: slotMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor

                    onClicked: function(mouse) {
                        if (mouse.button === Qt.LeftButton) {
                            Services.switchWorkspace(slotItem.wsIndex);
                        } else if (mouse.button === Qt.RightButton) {
                            Services.toggleWorkspace(slotItem.wsIndex);
                        }
                    }
                }
            }
        }
    }
}
