import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: barWindow
    property bool calendarOpen: false
    visible: Services.barVisible
    onVisibleChanged: if (!visible) barWindow.calendarOpen = false

    WlrLayershell.namespace: "omarchy-bar"
    WlrLayershell.layer: WlrLayer.Top
    anchors { top: true; left: true; right: true }
    exclusionMode: Services.barVisible ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: Services.barVisible ? Theme.barHeight : 0
    implicitHeight: Theme.barHeight; color: "transparent"
    readonly property string monitorName: barWindow.screen ? barWindow.screen.name : ""

    Rectangle {
        anchors.fill: parent; color: Theme.bg
        Behavior on color { ColorAnimation { duration: Theme.colorFadeDuration; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 1; color: Theme.alpha(Theme.border, 0.75)
            Behavior on color { ColorAnimation { duration: Theme.colorFadeDuration; easing.type: Easing.OutCubic } }
        }

        Row {
            anchors { left: parent.left; leftMargin: Theme.edgeMargin; verticalCenter: parent.verticalCenter } spacing: 2
            Workspaces { screenName: barWindow.monitorName; parentBarWindow: barWindow }
        }

        ClockWidget {
            id: centerClock; anchors.centerIn: parent; parentBarWindow: barWindow
            popupOpen: barWindow.calendarOpen; onTogglePopup: barWindow.calendarOpen = !barWindow.calendarOpen
        }
        IndicatorsWidget { anchors { right: centerClock.left; rightMargin: 2; verticalCenter: parent.verticalCenter } parentBarWindow: barWindow }

        Row {
            anchors { right: parent.right; rightMargin: Theme.edgeMargin; verticalCenter: parent.verticalCenter } spacing: 0
            TrayExpander { parentBarWindow: barWindow }
            KeyboardLayoutIcon { parentBarWindow: barWindow }
            BluetoothIcon { parentBarWindow: barWindow }
            NetworkIcon { parentBarWindow: barWindow }
            MicIcon { parentBarWindow: barWindow }
            AudioIcon { parentBarWindow: barWindow }
            CpuIcon { parentBarWindow: barWindow }
            RamIcon { parentBarWindow: barWindow }
            BatteryIcon { parentBarWindow: barWindow }
        }
    }

    CalendarPopup { barWindow: barWindow; anchorItem: centerClock; open: barWindow.calendarOpen; onRequestClose: barWindow.calendarOpen = false; onClosed: barWindow.calendarOpen = false }
}
