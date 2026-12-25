import QtQuick
import ".."

// Upstream Omarchy Network icon (󰤯/󰤟/󰤢/󰤥/󰤨 Wi-Fi, 󰀂 Ethernet, 󰤮 Disconnected; click -> kitty -- impala)
BarIconButton {
    id: root

    text: {
        if (!Services.netConnected) return "󰤮";
        if (Services.netType === "ethernet") return "󰀂";
        const s = Services.netSignal;
        if (s >= 60) return "󰤨";
        if (s >= 50) return "󰤥";
        if (s >= 40) return "󰤢";
        if (s >= 15) return "󰤟";
        return "󰤯";
    }

    tooltipText: {
        let lines = [];
        if (!Services.netConnected) {
            lines.push("Disconnected");
        } else if (Services.netType === "ethernet") {
            lines.push("Ethernet: " + Services.netSsid + (Services.netIp !== "" ? (" (" + Services.netIp + ")") : ""));
        } else {
            lines.push(Services.netSsid + (Services.netSignal > 0 ? (" (" + Services.netSignal + "%)") : ""));
            if (Services.netIp !== "") lines.push("IP: " + Services.netIp + " (" + Services.netDevice + ")");
        }
        if (Services.tailscaleRunning) {
            lines.push("Tailscale: " + Services.tailscaleIp + " (" + Services.tailscalePeersOnline + " peers)");
        }
        return lines.join("\n");
    }

    onLeftClicked: Services.openNetworkTui()
    onRightClicked: Services.openNetworkTui()
    onMiddleClicked: Services.copyTailscaleIp()
}
