import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// Sharp 0px Omarchy OSD Overlay (volume, brightness, keyboard backlight, mic, power profile, toggles)
PanelWindow {
    id: osdWindow

    visible: Services.osdVisible
    color: "transparent"

    WlrLayershell.namespace: "omarchy-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        bottom: true
    }

    margins {
        bottom: 64
    }

    implicitWidth: osdCard.width
    implicitHeight: osdCard.height

    mask: Region {}

    Rectangle {
        id: osdCard
        width: Math.max(220, contentRow.implicitWidth + 28)
        height: 44
        radius: 0
        color: Theme.alpha(Theme.bg, 0.96)
        border.width: 2
        border.color: Services.osdIsMuted ? Theme.urgent : Theme.accent

        Behavior on border.color {
            ColorAnimation { duration: 120; easing.type: Easing.OutCubic }
        }

        Row {
            id: contentRow
            anchors.centerIn: parent
            spacing: 12

            OpticalGlyph {
                width: 20
                height: 20
                anchors.verticalCenter: parent.verticalCenter
                text: Services.osdGlyph
                fontFamily: Theme.fontFamily
                fontSize: 16
                paintedSize: 15
                color: Services.osdIsMuted ? Theme.urgent : Theme.accent
            }

            // Progress bar mode (volume / brightness / keyboard backlight)
            Row {
                visible: Services.osdHasValue
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Text {
                        visible: Services.osdMessage !== ""
                        textFormat: Text.PlainText
                        text: Services.osdMessage
                        color: Theme.fg_dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        width: 140
                    }

                    Rectangle {
                        id: barTrack
                        width: 140
                        height: 6
                        radius: 0
                        color: Theme.alpha(Theme.fg, 0.14)

                        Rectangle {
                            height: parent.height
                            width: Math.round(barTrack.width * (Math.max(0, Math.min(100, Services.osdPercent)) / 100))
                            radius: 0
                            color: Services.osdIsMuted ? Theme.urgent : Theme.accent

                            Behavior on width {
                                NumberAnimation { duration: 95; easing.type: Easing.OutCubic }
                            }
                        }
                    }
                }

                Text {
                    width: 36
                    horizontalAlignment: Text.AlignRight
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: Services.osdPercent + "%"
                    color: Services.osdIsMuted ? Theme.urgent : Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    font.weight: Font.DemiBold
                }
            }

            // Icon + Message mode (mic mute, stay-awake, nightlight, DND, gaps, power profile, sink switch)
            Text {
                visible: !Services.osdHasValue
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: Services.osdMessage !== "" ? Services.osdMessage : Services.osdIconKey
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                font.weight: Font.DemiBold
            }
        }
    }
}
