pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// qmllint disable uncreatable-type
PanelWindow {
    id: root
    readonly property bool open: Services.osdVisible

    visible: root.open
    color: "transparent"

    WlrLayershell.namespace: "maxy-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors.bottom: true
    // qmllint disable missing-property
    margins.bottom: 64
    // qmllint enable missing-property
    implicitWidth: osdCard.width
    implicitHeight: osdCard.height
    mask: Region {}

    // Polished Frosted Glass Bottom OSD Capsule (#181A20BF over compositor blur, 1px #FFFFFF28 border, tnum numerals)
    Rectangle {
        id: osdCard
        width: Math.max(240, contentRow.implicitWidth + 32)
        height: 46
        radius: 23
        color: Qt.rgba(24 / 255, 26 / 255, 32 / 255, 191 / 255)
        border {
            width: 1
            color: Services.osdIsMuted
                ? Theme.alpha(Theme.urgent, 0.55)
                : Qt.rgba(1, 1, 1, 40 / 255)
        }
        Behavior on border.color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }

        // Subtle inner top specular glass rim
        Rectangle {
            anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 20; rightMargin: 20; topMargin: 1 }
            height: 1
            color: Qt.rgba(1, 1, 1, 0.08)
        }

        Row {
            id: contentRow
            anchors.centerIn: parent
            height: osdCard.height
            spacing: 12

            Item {
                width: 20
                height: contentRow.height

                OpticalGlyph {
                    width: 20
                    height: 20
                    anchors.centerIn: parent
                    text: Services.osdGlyph
                    fontFamily: Theme.fontFamily
                    fontSize: 16
                    paintedSize: 15
                    color: Services.osdIsMuted ? Theme.urgent : Theme.frostBlue
                }
            }

            Row {
                id: valueRow
                visible: Services.osdHasValue
                height: contentRow.height
                spacing: 10

                Item {
                    width: 142
                    height: valueRow.height

                    Column {
                        width: parent.width
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Text {
                            visible: Services.osdMessage !== ""
                            width: parent.width
                            textFormat: Text.PlainText
                            text: Services.osdMessage
                            color: Theme.frostFgDim
                            font { family: Theme.fontFamily; pixelSize: 10; weight: Font.Medium }
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            id: barTrack
                            width: 142
                            height: 6
                            radius: 3
                            color: Qt.rgba(1, 1, 1, 0.14)

                            Rectangle {
                                height: parent.height
                                radius: 3
                                width: Math.round(barTrack.width * (Math.max(0, Math.min(100, Services.osdPercent)) / 100))
                                color: Services.osdIsMuted ? Theme.urgent : Theme.frostBlue
                                Behavior on width { NumberAnimation { duration: 95; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                }

                Item {
                    width: 40
                    height: valueRow.height

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignRight
                        anchors.verticalCenter: parent.verticalCenter
                        textFormat: Text.PlainText
                        text: Services.osdPercent + "%"
                        color: Services.osdIsMuted ? Theme.urgent : Theme.frostFg
                        font {
                            family: Theme.fontFamily
                            pixelSize: Theme.fontSize
                            weight: Font.DemiBold
                            features: ({ "tnum": 1 })
                        }
                    }
                }
            }

            Item {
                visible: !Services.osdHasValue
                width: labelText.implicitWidth
                height: contentRow.height

                Text {
                    id: labelText
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: Services.osdMessage !== "" ? Services.osdMessage : Services.osdIconKey
                    color: Theme.frostFg
                    font {
                        family: Theme.fontFamily
                        pixelSize: Theme.fontSize
                        weight: Font.DemiBold
                        features: ({ "tnum": 1 })
                    }
                }
            }
        }
    }
}
// qmllint enable uncreatable-type
