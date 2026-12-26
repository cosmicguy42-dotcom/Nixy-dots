import QtQuick
import ".."

// RAM usage indicator (󰘚 NN%; tooltip shows exact used / total GiB + %; click -> floating-btop)
BarIconButton {
    id: root

    text: "󰘚"
    labelText: Services.ramPercent + "%"
    iconColor: Services.ramPercent >= 90
        ? Theme.urgent
        : (Services.ramPercent >= 80 ? Theme.yellow : Theme.fg)

    tooltipText: "RAM: " + Services.ramUsedGiB + " / " + Services.ramTotalGiB + " GiB (" + Services.ramPercent + "%)\n"
        + "Click: System monitor (btop)"

    onLeftClicked: Services.openSystemMonitor()
    onRightClicked: Services.openSystemMonitor()
}
