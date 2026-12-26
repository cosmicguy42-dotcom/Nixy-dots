import QtQuick
import Quickshell
import ".."

// Native upstream Omarchy 3x3 dot-grid Tailscale mark (from shell/plugins/panels/tailscale/TailscaleIcon.qml)
Item {
    id: root

    property var parentBarWindow: null

    implicitWidth: Theme.iconSlot
    implicitHeight: Theme.barHeight

    readonly property bool connected: Services.tailscaleRunning

    Item {
        id: gridMark
        width: Theme.iconSize
        height: Theme.iconSize
        anchors.centerIn: parent
        opacity: root.connected ? 1.0 : 0.45
        scale: tsMouse.pressed ? 0.9 : 1.0

        readonly property real dotSize: 2.8
        readonly property real mid: (width - dotSize) / 2
        readonly property real end: width - dotSize

        component Dot: Rectangle {
            width: gridMark.dotSize
            height: gridMark.dotSize
            radius: width / 2
            color: tsMouse.containsMouse ? Theme.accent : Theme.fg
        }

        Dot { x: 0;            y: 0;            opacity: 0.28 }
        Dot { x: gridMark.mid; y: 0;            opacity: 0.28 }
        Dot { x: gridMark.end; y: 0;            opacity: 0.28 }
        Dot { x: 0;            y: gridMark.mid; opacity: 1.0 }
        Dot { x: gridMark.mid; y: gridMark.mid; opacity: 1.0 }
        Dot { x: gridMark.end; y: gridMark.mid; opacity: 1.0 }
        Dot { x: 0;            y: gridMark.end; opacity: 0.28 }
        Dot { x: gridMark.mid; y: gridMark.end; opacity: 1.0 }
        Dot { x: gridMark.end; y: gridMark.end; opacity: 0.28 }

        Rectangle {
            visible: !root.connected
            anchors.centerIn: parent
            width: parent.width * 1.2
            height: 1.5
            color: Theme.fg
            rotation: -45
        }
    }

    MouseArea {
        id: tsMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: function(mouse) {
            if (mouse.button === Qt.LeftButton) {
                Services.copyTailscaleIp();
            } else {
                Quickshell.execDetached([
                    "kitty", "--class", "floating-tui", "-e", "sh", "-c",
                    "tailscale status; echo ''; read -n 1 -s -r -p 'Press any key to close...'"
                ]);
            }
        }
    }

    TooltipPopup {
        barWindow: root.parentBarWindow
        targetItem: root
        text: Services.tailscaleRunning
            ? ("Tailscale: Connected (" + (Services.tailscaleHost || "nixos") + ")"
               + "\nIP: " + Services.tailscaleIp
               + "\nOnline peers: " + Services.tailscalePeersOnline
               + "\nLeft-click: Copy IP · Right-click: Status")
            : "Tailscale: Stopped\nRight-click: Status"
        shown: tsMouse.containsMouse && !tsMouse.pressed
    }
}
