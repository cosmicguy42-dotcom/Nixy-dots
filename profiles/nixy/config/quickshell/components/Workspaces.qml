import QtQuick
import ".."

Item {
    id: root
    required property string screenName
    property var parentBarWindow: null
    readonly property var workspaces: Services.visibleWorkspacesForScreen(root.screenName)
    property real wheelAccum: 0

    implicitHeight: Theme.barHeight; implicitWidth: wsRow.implicitWidth + 2
    WheelHandler { onWheel: function(e) { root.wheelAccum += e.angleDelta.y; if (Math.abs(root.wheelAccum) >= 120) { const s = root.wheelAccum > 0 ? -1 : 1; root.wheelAccum = 0; Services.stepWorkspace(root.screenName, s); } } }

    Row {
        id: wsRow; height: parent.height; spacing: 1
        Repeater {
            model: root.workspaces
            delegate: Item {
                id: slotItem
                readonly property bool isActive: Boolean(modelData.is_active)
                readonly property bool isUrgent: Boolean(modelData.is_urgent)
                readonly property bool isOccupied: Number(modelData.client_count || 0) > 0
                readonly property int wsIndex: Number(modelData.index || 1)
                readonly property bool useIconGlyph: isActive || wsIndex > 5
                readonly property color fgColor: isUrgent ? Theme.urgent : (isActive ? Theme.accent : Theme.fg)

                width: 20; height: Theme.barHeight
                opacity: (isActive || isUrgent || isOccupied) ? 1.0 : (slotMouse.containsMouse ? 0.8 : 0.5)
                Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                property real pressScale: slotMouse.pressed ? 0.9 : 1.0
                Behavior on pressScale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                Text {
                    id: numLabel; visible: !slotItem.useIconGlyph; anchors.centerIn: parent
                    anchors.verticalCenterOffset: (numMetrics.descent - numMetrics.ascent + numMetrics.tightBoundingRect("0").height) / 2
                    textFormat: Text.PlainText; text: String(slotItem.wsIndex); color: slotItem.fgColor
                    font { family: Theme.fontFamily; pixelSize: Theme.fontSize } renderType: Text.NativeRendering; scale: slotItem.pressScale
                    Behavior on color { ColorAnimation { duration: Theme.colorFadeDuration; easing.type: Easing.OutCubic } }
                }
                FontMetrics { id: numMetrics; font: numLabel.font }
                OpticalGlyph { visible: slotItem.useIconGlyph; width: Theme.iconCanvas; height: Theme.iconCanvas; anchors.centerIn: parent; scale: slotItem.pressScale; text: slotItem.isActive ? "󱓻" : ""; fontFamily: Theme.fontFamily; fontSize: Theme.iconFont; paintedSize: slotItem.isActive ? Theme.iconSize : 10; color: slotItem.fgColor }
                MouseArea { id: slotMouse; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor; onClicked: function(m) { if (m.button === Qt.LeftButton) Services.switchWorkspace(slotItem.wsIndex); else Services.toggleWorkspace(slotItem.wsIndex); } }
            }
        }
    }
}
