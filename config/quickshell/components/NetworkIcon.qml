import QtQuick
import ".."

BarIconButton {
    text: !Services.netConnected ? "󰤮" : (Services.netType === "ethernet" ? "󰀂"
        : (Services.netSignal >= 60 ? "󰤨" : (Services.netSignal >= 50 ? "󰤥" : (Services.netSignal >= 40 ? "󰤢" : (Services.netSignal >= 15 ? "󰤟" : "󰤯")))))
    tooltipText: {
        const l = [];
        if (!Services.netConnected) l.push("Disconnected");
        else if (Services.netType === "ethernet") l.push("Ethernet: " + Services.netSsid + (Services.netIp !== "" ? (" (" + Services.netIp + ")") : ""));
        else { l.push(Services.netSsid + (Services.netSignal > 0 ? (" (" + Services.netSignal + "%)") : "")); if (Services.netIp !== "") l.push("IP: " + Services.netIp + " (" + Services.netDevice + ")"); }
        if (Services.tailscaleRunning) l.push("Tailscale: " + Services.tailscaleIp + " (" + Services.tailscalePeersOnline + " peers)");
        return l.join("\n");
    }
    onLeftClicked: Services.openNetworkTui()
    onRightClicked: Services.openNetworkTui()
    onMiddleClicked: Services.copyTailscaleIp()
}
