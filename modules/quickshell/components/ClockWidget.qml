import QtQuick
import ".."

Item {
    id: root
    property var parentBarWindow: null; property bool popupOpen: false
    signal togglePopup()
    implicitHeight: Theme.barHeight; implicitWidth: Math.ceil(clockLabel.implicitWidth + 17.5)

    Text {
        id: clockLabel; anchors.centerIn: parent
        anchors.verticalCenterOffset: (clockMetrics.descent - clockMetrics.ascent + clockMetrics.tightBoundingRect("0").height) / 2
        textFormat: Text.PlainText; text: Services.clockDisplayText; color: Theme.fg
        font { family: Theme.fontFamily; pixelSize: Theme.fontSize } renderType: Text.NativeRendering
        Behavior on color { ColorAnimation { duration: Theme.colorFadeDuration; easing.type: Easing.OutCubic } }
    }
    FontMetrics { id: clockMetrics; font: clockLabel.font }
    Rectangle { visible: root.popupOpen; width: clockLabel.implicitWidth; height: 1; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 2 } color: Theme.fg }
    MouseArea { id: mouseArea; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton; cursorShape: Qt.PointingHandCursor; onClicked: function(m) { if (m.button === Qt.LeftButton) root.togglePopup(); else Services.toggleClockFormat(); } }
    TooltipPopup { barWindow: root.parentBarWindow; targetItem: root; text: Services.fullDateText + "\nLeft-click: Calendar · Right-click: Toggle format"; shown: !root.popupOpen && mouseArea.containsMouse && !mouseArea.pressed }
}
