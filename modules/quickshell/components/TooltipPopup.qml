import QtQuick
import Quickshell
import ".."

// Crisp flat Omarchy tooltip matching upstream shell/plugins/bar/Bar.qml tooltipBubble
Item {
    id: root

    property var barWindow: null
    property Item targetItem: null
    property string text: ""
    property bool shown: false

    property bool _openNow: false

    onShownChanged: {
        if (root.shown) {
            delayTimer.restart();
        } else {
            delayTimer.stop();
            root._openNow = false;
        }
    }

    Timer {
        id: delayTimer
        interval: 350
        repeat: false
        onTriggered: {
            if (root.shown) root._openNow = true;
        }
    }

    PopupWindow {
        id: popup
        visible: root._openNow && root.barWindow !== null && root.targetItem !== null && root.text !== ""
        color: "transparent"

        anchor.window: root.barWindow
        anchor.item: root.targetItem
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        anchor.margins.top: 6
        anchor.adjustment: PopupAdjustment.SlideX | PopupAdjustment.FlipY

        implicitWidth: Math.ceil(bubble.implicitWidth)
        implicitHeight: Math.ceil(bubble.implicitHeight)

        mask: Region {}

        Rectangle {
            id: bubble
            implicitWidth: label.implicitWidth + 20
            implicitHeight: label.implicitHeight + 14
            radius: Theme.cornerRadius
            color: Theme.bg_alt
            border.width: 1
            border.color: Theme.alpha(Theme.accent, 0.65)

            Text {
                id: label
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: root.text
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                lineHeight: 1.25
            }
        }
    }
}
