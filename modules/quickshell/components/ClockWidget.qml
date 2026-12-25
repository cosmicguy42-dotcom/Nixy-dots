import QtQuick
import ".."

// Upstream Omarchy Center Clock (shell/plugins/panels/clock/BarWidget.qml):
// Primary: "dddd HH:mm" (e.g. "Friday 18:15")
// Alt:     "dd MMMM Www yyyy" (e.g. "25 December W52 2026")
// Left-click toggles Calendar popup; Right-click toggles primary/alt date format.
Item {
    id: root

    property var parentBarWindow: null
    property bool popupOpen: false
    signal togglePopup()

    implicitHeight: Theme.barHeight
    implicitWidth: Math.ceil(clockLabel.implicitWidth + 17.5)

    Text {
        id: clockLabel
        anchors.centerIn: parent
        anchors.verticalCenterOffset: (clockMetrics.descent - clockMetrics.ascent + clockMetrics.tightBoundingRect("0").height) / 2
        textFormat: Text.PlainText
        text: Services.clockDisplayText
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        renderType: Text.NativeRendering

        Behavior on color {
            ColorAnimation { duration: Theme.colorFadeDuration; easing.type: Easing.OutCubic }
        }
    }

    FontMetrics {
        id: clockMetrics
        font: clockLabel.font
    }

    // Subtle 1px underline mark when Calendar popup is open (matching upstream openPanelIndicator)
    Rectangle {
        visible: root.popupOpen
        width: clockLabel.implicitWidth
        height: 1
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        color: Theme.fg
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor

        onClicked: function(mouse) {
            if (mouse.button === Qt.LeftButton) {
                root.togglePopup();
            } else if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                Services.toggleClockFormat();
            }
        }
    }

    TooltipPopup {
        barWindow: root.parentBarWindow
        targetItem: root
        text: Services.fullDateText + "\nLeft-click: Calendar · Right-click: Toggle format"
        shown: !root.popupOpen && mouseArea.containsMouse && !mouseArea.pressed
    }
}
