import QtQuick
import ".."

BarIconButton {
    text: "󰘚"
    labelText: Services.ramPercent + "%"
    iconColor: Services.ramPercent >= 90 ? Theme.urgent : (Services.ramPercent >= 80 ? Theme.yellow : Theme.fg)
    tooltipText: "RAM: " + Services.ramUsedGiB + " / " + Services.ramTotalGiB + " GiB (" + Services.ramPercent + "%)\nClick: System monitor (btop)"
    onLeftClicked: Services.openSystemMonitor()
    onRightClicked: Services.openSystemMonitor()
}
