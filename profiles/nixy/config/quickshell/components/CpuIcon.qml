import QtQuick
import ".."

BarIconButton {
    text: "󰍛"
    labelText: Services.cpuPercent + "%"
    iconColor: Services.cpuPercent >= 90 ? Theme.urgent : (Services.cpuPercent >= 75 ? Theme.yellow : Theme.fg)
    tooltipText: "CPU: " + Services.cpuPercent + "% (" + Services.cpuCores + (Services.cpuCores === 1 ? " core" : " cores") + ")\nLoad avg: " + Services.cpuLoadAvg + "\nClick: System monitor (btop)"
    onLeftClicked: Services.openSystemMonitor()
    onRightClicked: Services.openSystemMonitor()
}
