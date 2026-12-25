import QtQuick
import ".."

// Upstream Omarchy Battery icon (󰁺..󰁹 / charging 󰢜..󰂅 / plugged ; warning/critical colors)
BarIconButton {
    id: root

    visible: Services.batteryAvailable

    readonly property bool isCritical: !Services.batteryPlugged && Services.batteryPercent <= 10
    readonly property bool isWarning: !Services.batteryPlugged && Services.batteryPercent > 10 && Services.batteryPercent <= 20

    iconColor: {
        if (isCritical) return Theme.urgent;
        if (isWarning) return Theme.yellow;
        return Theme.fg;
    }

    text: {
        const chargingIcons = ["󰢜", "󰂆", "󰂇", "󰂈", "󰢝", "󰂉", "󰢞", "󰂊", "󰂋", "󰂅"];
        const defaultIcons = ["󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"];
        const idx = Math.max(0, Math.min(9, Math.floor(Services.batteryPercent / 10) - (Services.batteryPercent === 100 ? 1 : 0)));

        if (Services.batteryCharging) {
            return chargingIcons[Math.max(0, Math.min(9, Math.floor(Services.batteryPercent / 10)))];
        }
        if (Services.batteryPlugged) {
            return Services.batteryPercent >= 98 ? "󰂅" : "";
        }
        return defaultIcons[Math.max(0, Math.min(9, Math.floor(Services.batteryPercent / 10)))];
    }

    tooltipText: {
        let stateStr = Services.batteryStatus + ": " + Services.batteryPercent + "%";
        if (Services.batteryWatts !== "") stateStr += " (" + Services.batteryWatts + ")";
        if (Services.brightnessAvailable) stateStr += "\nBrightness: " + Services.brightnessPercent + "% (scroll)";
        stateStr += "\nClick: Power menu · Right-click: Lock";
        return stateStr;
    }

    onLeftClicked: Services.openPowerMenu()
    onRightClicked: Services.lockScreen()
    onScrolled: function(deltaY) {
        Services.adjustBrightness(deltaY > 0 ? 5 : -5);
    }
}
