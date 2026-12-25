import QtQuick
import Quickshell.Bluetooth
import ".."

// Upstream Omarchy Bluetooth icon ( enabled/connected, 󰂲 off; click -> kitty -- bluetui)
BarIconButton {
    id: root

    text: Services.btEnabled ? "" : "󰂲"
    dimmed: !Services.btEnabled

    tooltipText: {
        if (!Services.btAvailable) return "Bluetooth: No adapter";
        if (!Services.btEnabled) return "Bluetooth: Off (" + Services.btAdapterName + ")\nLeft-click: bluetui · Right-click: Power on";
        if (Services.btConnectedCount > 0) {
            return "Devices connected: " + Services.btConnectedCount + "\n" + Services.btConnectedSummary;
        }
        return Services.btAdapterName + "\nDevices connected: 0";
    }

    onLeftClicked: Services.openBluetoothTui()
    onRightClicked: {
        if (Bluetooth.defaultAdapter) {
            Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled;
        } else {
            Services.openBluetoothTui();
        }
    }
}
