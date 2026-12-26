import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// 1:1 Omarchy-styled NixOS Status Bar:
// - 26px flat edge-to-edge solid @background bar, zero pills, zero borders, 12px JetBrainsMono Nerd Font
// - Left:   Workspaces (1..5, active 󱓻, higher , 0.5 empty opacity)
// - Center: Active Indicators + Clock ("dddd HH:mm" / "dd MMMM Www yyyy")
// - Right:  Tray Expander () · Keyboard · Bluetooth · Network · Mic · Audio · CPU · RAM · Battery
PanelWindow {
    id: barWindow

    property bool calendarOpen: false

    visible: Services.barVisible
    onVisibleChanged: {
        if (!visible) barWindow.calendarOpen = false;
    }

    WlrLayershell.namespace: "omarchy-bar"
    WlrLayershell.layer: WlrLayer.Top

    anchors {
        top: true
        left: true
        right: true
    }

    margins {
        top: 0
        left: 0
        right: 0
        bottom: 0
    }

    exclusionMode: Services.barVisible ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: Services.barVisible ? Theme.barHeight : 0
    implicitHeight: Theme.barHeight
    color: "transparent"

    readonly property string monitorName: barWindow.screen ? barWindow.screen.name : ""

    Rectangle {
        id: barSurface
        anchors.fill: parent
        color: Theme.bg

        Behavior on color {
            ColorAnimation { duration: Theme.colorFadeDuration; easing.type: Easing.OutCubic }
        }

        // Crisp 1px bottom hairline synced to Theme.border
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: Theme.alpha(Theme.border, 0.75)

            Behavior on color {
                ColorAnimation { duration: Theme.colorFadeDuration; easing.type: Easing.OutCubic }
            }
        }

        // =====================================================================
        // LEFT: Workspaces
        // =====================================================================
        Row {
            id: leftModules
            anchors.left: parent.left
            anchors.leftMargin: Theme.edgeMargin
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Workspaces {
                screenName: barWindow.monitorName
                parentBarWindow: barWindow
            }
        }

        // =====================================================================
        // CENTER: Clock pinned to exact horizontal center + Active Indicators
        // =====================================================================
        ClockWidget {
            id: centerClock
            anchors.centerIn: parent
            parentBarWindow: barWindow
            popupOpen: barWindow.calendarOpen
            onTogglePopup: {
                barWindow.calendarOpen = !barWindow.calendarOpen;
            }
        }

        IndicatorsWidget {
            anchors.right: centerClock.left
            anchors.rightMargin: 2
            anchors.verticalCenter: parent.verticalCenter
            parentBarWindow: barWindow
        }

        // =====================================================================
        // RIGHT: Tray · Keyboard · Bluetooth · Network · Mic · Audio · CPU · RAM · Battery
        // =====================================================================
        Row {
            id: rightModules
            anchors.right: parent.right
            anchors.rightMargin: Theme.edgeMargin
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            TrayExpander {
                parentBarWindow: barWindow
            }

            KeyboardLayoutIcon {
                parentBarWindow: barWindow
            }

            BluetoothIcon {
                parentBarWindow: barWindow
            }

            NetworkIcon {
                parentBarWindow: barWindow
            }

            MicIcon {
                parentBarWindow: barWindow
            }

            AudioIcon {
                parentBarWindow: barWindow
            }

            CpuIcon {
                parentBarWindow: barWindow
            }

            RamIcon {
                parentBarWindow: barWindow
            }

            BatteryIcon {
                parentBarWindow: barWindow
            }
        }
    }

    CalendarPopup {
        barWindow: barWindow
        anchorItem: centerClock
        open: barWindow.calendarOpen
        onRequestClose: {
            barWindow.calendarOpen = false;
        }
        onClosed: {
            barWindow.calendarOpen = false;
        }
    }
}
