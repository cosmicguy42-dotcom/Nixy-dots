import QtQuick
import ".."

// Upstream Omarchy flat borderless bar slot:
// - Icon-only mode (labelText === ""): 27x26 slot (12px optical glyph + 7.5px margin each side)
// - Icon + text readout mode (labelText !== ""): crisp optical glyph + JetBrainsMono Nerd Font readout
Item {
    id: root

    property string text: ""
    property string labelText: ""
    property string fontFamily: Theme.fontFamily
    property int labelFontSize: Theme.fontSizeSmall
    property real paintedSize: Theme.iconSize
    property color iconColor: Theme.fg
    property bool dimmed: false
    property bool interactive: true
    property string tooltipText: ""
    property var parentBarWindow: null
    property real slotWidth: Theme.iconSlot
    property real horizontalPadding: 7.5
    property real iconLabelSpacing: 5

    signal leftClicked()
    signal rightClicked()
    signal middleClicked()
    signal scrolled(int deltaY)

    readonly property bool hovered: mouseArea.containsMouse
    readonly property bool hasLabel: root.labelText !== ""
    readonly property color effectiveColor: root.hovered ? Theme.accent : root.iconColor

    implicitWidth: root.hasLabel
        ? Math.ceil(labeledRow.implicitWidth + root.horizontalPadding * 2)
        : root.slotWidth
    implicitHeight: Theme.barHeight
    opacity: root.dimmed ? 0.5 : 1.0

    Behavior on opacity {
        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
    }

    property real pressScale: (root.interactive && mouseArea.pressed) ? (root.hasLabel ? 0.94 : 0.9) : 1.0
    Behavior on pressScale {
        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
    }

    OpticalGlyph {
        visible: !root.hasLabel
        width: Theme.iconCanvas
        height: Theme.iconCanvas
        anchors.centerIn: parent
        scale: root.pressScale
        text: root.text
        fontFamily: root.fontFamily
        fontSize: Theme.iconFont
        paintedSize: root.paintedSize
        color: root.effectiveColor
    }

    Row {
        id: labeledRow
        visible: root.hasLabel
        anchors.centerIn: parent
        height: Theme.barHeight
        spacing: root.iconLabelSpacing
        scale: root.pressScale

        Item {
            width: Math.max(Theme.iconSize, 13)
            height: Theme.barHeight

            OpticalGlyph {
                width: Theme.iconCanvas
                height: Theme.iconCanvas
                anchors.centerIn: parent
                text: root.text
                fontFamily: root.fontFamily
                fontSize: Theme.iconFont
                paintedSize: root.paintedSize
                color: root.effectiveColor
            }
        }

        Item {
            width: Math.ceil(valueLabel.implicitWidth)
            height: Theme.barHeight

            Text {
                id: valueLabel
                anchors.centerIn: parent
                anchors.verticalCenterOffset: (labelMetrics.descent - labelMetrics.ascent + labelMetrics.tightBoundingRect("0").height) / 2
                textFormat: Text.PlainText
                text: root.labelText
                color: root.effectiveColor
                font.family: root.fontFamily
                font.pixelSize: root.labelFontSize
                font.weight: Font.Medium
                renderType: Text.NativeRendering

                Behavior on color {
                    ColorAnimation { duration: Theme.colorFadeDuration; easing.type: Easing.OutCubic }
                }
            }
        }
    }

    FontMetrics {
        id: labelMetrics
        font: valueLabel.font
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
