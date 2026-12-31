import QtQuick
import Quickshell.Bluetooth
import ".."

BarIconButton {
    text: Services.btEnabled ? "" : "󰂲"
    dimmed: !Services.btEnabled
    tooltipText: !Services.btAvailable ? "Bluetooth: No adapter"
        : (!Services.btEnabled ? ("Bluetooth: Off (" + Services.btAdapterName + ")\nLeft-click: bluetui · Right-click: Power on")
        : (Services.btConnectedCount > 0 ? ("Devices connected: " + Services.btConnectedCount + "\n" + Services.btConnectedSummary)
        : (Services.btAdapterName + "\nDevices connected: 0")))
    onLeftClicked: Services.openBluetoothTui()
    onRightClicked: if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled; else Services.openBluetoothTui()
}
