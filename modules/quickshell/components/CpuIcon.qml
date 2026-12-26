import QtQuick
import ".."

// CPU usage indicator (󰍛 NN%; tooltip shows load avg & cores; click -> floating-btop)
BarIconButton {
    id: root

    text: "󰍛"
    labelText: Services.cpuPercent + "%"
    iconColor: Services.cpuPercent >= 90
        ? Theme.urgent
        : (Services.cpuPercent >= 75 ? Theme.yellow : Theme.fg)

    tooltipText: "CPU: " + Services.cpuPercent + "% (" + Services.cpuCores + (Services.cpuCores === 1 ? " core" : " cores") + ")\n"
        + "Load avg: " + Services.cpuLoadAvg + "\n"
        + "Click: System monitor (btop)"

    onLeftClicked: Services.openSystemMonitor()
    onRightClicked: Services.openSystemMonitor()
}
