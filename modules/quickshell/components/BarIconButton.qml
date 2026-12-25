import QtQuick
import ".."

// Upstream Omarchy flat borderless 27x26 icon slot (12px icon + 7.5px margin each side)
Item {
    id: root

    property string text: ""
    property string fontFamily: Theme.fontFamily
    property real paintedSize: Theme.iconSize
    property color iconColor: Theme.fg
    property bool dimmed: false
    property bool interactive: true
    property string tooltipText: ""
    property var parentBarWindow: null
    property real slotWidth: Theme.iconSlot

    signal leftClicked()
    signal rightClicked()
    signal middleClicked()
    signal scrolled(int deltaY)

    readonly property bool hovered: mouseArea.containsMouse

    implicitWidth: root.slotWidth
    implicitHeight: Theme.barHeight
    opacity: root.dimmed ? 0.5 : 1.0

    Behavior on opacity {
        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
    }

    property real pressScale: (root.interactive && mouseArea.pressed) ? 0.9 : 1.0
    Behavior on pressScale {
        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
    }

    OpticalGlyph {
        width: Theme.iconCanvas
        height: Theme.iconCanvas
        anchors.centerIn: parent
        scale: root.pressScale
        text: root.text
        fontFamily: root.fontFamily
        fontSize: Theme.iconFont
        paintedSize: root.paintedSize
        color: root.hovered ? Theme.accent : root.iconColor
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.interactive
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor

        onClicked: function(mouse) {
            if (!root.interactive) return;
            if (mouse.button === Qt.LeftButton) root.leftClicked();
            else if (mouse.button === Qt.RightButton) root.rightClicked();
            else if (mouse.button === Qt.MiddleButton) root.middleClicked();
        }

        onWheel: function(wheel) {
            if (wheel.angleDelta.y !== 0) {
                root.scrolled(wheel.angleDelta.y);
            }
        }
    }

    TooltipPopup {
        barWindow: root.parentBarWindow
        targetItem: root
        text: root.tooltipText
        shown: root.tooltipText !== "" && mouseArea.containsMouse && !mouseArea.pressed
    }
}
