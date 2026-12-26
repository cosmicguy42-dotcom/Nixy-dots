import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    visible: Services.osdVisible; color: "transparent"
    WlrLayershell.namespace: "omarchy-osd"; WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None; exclusionMode: ExclusionMode.Ignore
    anchors.bottom: true; margins.bottom: 64
    implicitWidth: osdCard.width; implicitHeight: osdCard.height; mask: Region {}

    Rectangle {
        id: osdCard
        width: Math.max(220, contentRow.implicitWidth + 28); height: 44; radius: 0
        color: Theme.alpha(Theme.bg, 0.96); border { width: 2; color: Services.osdIsMuted ? Theme.urgent : Theme.accent }
        Behavior on border.color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }

        Row {
            id: contentRow; anchors.centerIn: parent; spacing: 12
            OpticalGlyph { width: 20; height: 20; anchors.verticalCenter: parent.verticalCenter; text: Services.osdGlyph; fontFamily: Theme.fontFamily; fontSize: 16; paintedSize: 15; color: Services.osdIsMuted ? Theme.urgent : Theme.accent }

            Row {
                visible: Services.osdHasValue; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                Column {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    Text { visible: Services.osdMessage !== ""; textFormat: Text.PlainText; text: Services.osdMessage; color: Theme.fg_dim; font { family: Theme.fontFamily; pixelSize: 10 } elide: Text.ElideRight; width: 140 }
                    Rectangle {
                        id: barTrack; width: 140; height: 6; radius: 0; color: Theme.alpha(Theme.fg, 0.14)
                        Rectangle { height: parent.height; radius: 0; width: Math.round(barTrack.width * (Math.max(0, Math.min(100, Services.osdPercent)) / 100)); color: Services.osdIsMuted ? Theme.urgent : Theme.accent; Behavior on width { NumberAnimation { duration: 95; easing.type: Easing.OutCubic } } }
                    }
                }
                Text { width: 36; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: Services.osdPercent + "%"; color: Services.osdIsMuted ? Theme.urgent : Theme.fg; font { family: Theme.fontFamily; pixelSize: Theme.fontSize; weight: Font.DemiBold } }
            }

            Text { visible: !Services.osdHasValue; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: Services.osdMessage !== "" ? Services.osdMessage : Services.osdIconKey; color: Theme.fg; font { family: Theme.fontFamily; pixelSize: Theme.fontSize; weight: Font.DemiBold } }
        }
    }
}
