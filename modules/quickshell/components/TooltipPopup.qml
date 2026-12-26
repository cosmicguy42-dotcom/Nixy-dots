import QtQuick
import Quickshell
import ".."

Item {
    id: root
    property var barWindow: null; property Item targetItem: null; property string text: ""
    property bool shown: false; property bool _openNow: false

    onShownChanged: { if (root.shown) delayTimer.restart(); else { delayTimer.stop(); root._openNow = false; } }
    Timer { id: delayTimer; interval: 350; repeat: false; onTriggered: if (root.shown) root._openNow = true }

    PopupWindow {
        visible: root._openNow && root.barWindow !== null && root.targetItem !== null && root.text !== ""; color: "transparent"
        anchor { window: root.barWindow; item: root.targetItem; edges: Edges.Bottom; gravity: Edges.Bottom; margins.top: 6; adjustment: PopupAdjustment.SlideX | PopupAdjustment.FlipY }
        implicitWidth: Math.ceil(bubble.implicitWidth); implicitHeight: Math.ceil(bubble.implicitHeight); mask: Region {}
        Rectangle {
            id: bubble; implicitWidth: label.implicitWidth + 20; implicitHeight: label.implicitHeight + 14
            radius: Theme.cornerRadius; color: Theme.bg_alt; border { width: 1; color: Theme.alpha(Theme.accent, 0.65) }
            Text { id: label; anchors.centerIn: parent; textFormat: Text.PlainText; text: root.text; color: Theme.fg; lineHeight: 1.25; font { family: Theme.fontFamily; pixelSize: Theme.fontSize } }
        }
    }
}
