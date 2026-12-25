import QtQuick
import ".."

// Upstream Omarchy CPU icon (󰍛 icon-only; tooltip shows CPU & RAM %; click -> kitty -- btop)
BarIconButton {
    id: root

    text: "󰍛"
    iconColor: (Services.cpuPercent >= 90 || Services.ramPercent >= 90) ? Theme.urgent : Theme.fg

    tooltipText: "CPU: " + Services.cpuPercent + "%\nRAM: "
        + Services.ramUsedGiB + " / " + Services.ramTotalGiB + " GiB (" + Services.ramPercent + "%)"

    onLeftClicked: Services.openSystemMonitor()
    onRightClicked: Services.openSystemMonitor()
}
