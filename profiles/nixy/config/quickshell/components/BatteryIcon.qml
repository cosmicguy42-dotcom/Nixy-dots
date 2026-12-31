import QtQuick
import ".."

BarIconButton {
    visible: Services.batteryAvailable
    readonly property bool isCritical: !Services.batteryPlugged && Services.batteryPercent <= 10
    readonly property bool isWarning: !Services.batteryPlugged && Services.batteryPercent > 10 && Services.batteryPercent <= 20
    iconColor: isCritical ? Theme.urgent : (isWarning ? Theme.yellow : Theme.fg)
    text: {
        const ch = ["󰢜", "󰂆", "󰂇", "󰂈", "󰢝", "󰂉", "󰢞", "󰂊", "󰂋", "󰂅"], df = ["󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"];
        const i = Math.max(0, Math.min(9, Math.floor(Services.batteryPercent / 10)));
        return Services.batteryCharging ? ch[i] : (Services.batteryPlugged ? (Services.batteryPercent >= 98 ? "󰂅" : "") : df[i]);
    }
    labelText: Services.batteryPercent + "%"
    tooltipText: Services.batteryStatus + ": " + Services.batteryPercent + "%"
        + (Services.batteryWatts !== "" ? (" (" + Services.batteryWatts + ")") : "")
        + (Services.brightnessAvailable ? ("\nBrightness: " + Services.brightnessPercent + "% (scroll)") : "")
        + "\nClick: Power menu · Right-click: Lock"
    onLeftClicked: Services.openPowerMenu()
    onRightClicked: Services.lockScreen()
    onScrolled: function(deltaY) { Services.adjustBrightness(deltaY > 0 ? 5 : -5); }
}
