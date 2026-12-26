import QtQuick
import ".."

// Compact Keyboard Layout indicator (US / FR) shown when >1 layout is configured
Item {
    id: root

    property var parentBarWindow: null

    visible: Services.kbMultiLayout
    implicitWidth: visible ? Math.max(24, codeLabel.implicitWidth + 10) : 0
    implicitHeight: Theme.barHeight

    Text {
        id: codeLabel
        anchors.centerIn: parent
        anchors.verticalCenterOffset: (kbMetrics.descent - kbMetrics.ascent + kbMetrics.tightBoundingRect("0").height) / 2
        textFormat: Text.PlainText
        text: Services.kbShortCode
        color: kbMouse.containsMouse ? Theme.accent : Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 11
        font.weight: Font.DemiBold
        renderType: Text.NativeRendering
        scale: kbMouse.pressed ? 0.9 : 1.0

        Behavior on color {
            ColorAnimation { duration: Theme.colorFadeDuration; easing.type: Easing.OutCubic }
        }
    }

    FontMetrics {
        id: kbMetrics
        font: codeLabel.font
    }

    MouseArea {
        id: kbMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: Services.switchKeyboardLayout()
    }

    TooltipPopup {
        barWindow: root.parentBarWindow
        targetItem: root
        text: "Keyboard Layout: " + Services.kbFullName + "\nClick to switch layout"
        shown: kbMouse.containsMouse && !kbMouse.pressed
    }
}
