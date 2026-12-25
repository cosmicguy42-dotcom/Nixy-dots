pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import Quickshell.Bluetooth

Singleton {
    id: root

    // =========================================================================
    // 1. CLOCK & DATE (Upstream Omarchy formats: "dddd HH:mm" & "dd MMMM Www yyyy")
    // =========================================================================
    SystemClock {
        id: sysClock
        precision: SystemClock.Seconds
    }

    property bool clockAltMode: false
    readonly property var enLocale: Qt.locale("en_US")
    readonly property date currentDate: sysClock.date

    function isoWeekNumber(d) {
        const target = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
        const dayNr = (target.getUTCDay() + 6) % 7;
        target.setUTCDate(target.getUTCDate() - dayNr + 3);
        const firstThursday = target.valueOf();
        target.setUTCMonth(0, 1);
        if (target.getUTCDay() !== 4) {
            target.setUTCMonth(0, 1 + ((4 - target.getUTCDay()) + 7) % 7);
        }
        const week = 1 + Math.ceil((firstThursday - target.valueOf()) / 604800000);
        return week < 10 ? ("0" + week) : String(week);
    }

    readonly property string clockPrimaryText: sysClock.date.toLocaleString(root.enLocale, "dddd HH:mm")
    readonly property string clockAltText: {
        const d = sysClock.date;
        const wk = root.isoWeekNumber(d);
        return d.toLocaleString(root.enLocale, "dd MMMM ") + "W" + wk + d.toLocaleString(root.enLocale, " yyyy");
    }
    readonly property string clockDisplayText: root.clockAltMode ? root.clockAltText : root.clockPrimaryText
    readonly property string timeWithSeconds: sysClock.date.toLocaleString(root.enLocale, "HH:mm:ss")
    readonly property string fullDateText: sysClock.date.toLocaleString(root.enLocale, "dddd, d MMMM yyyy") + " · W" + root.isoWeekNumber(sysClock.date)

    function toggleClockFormat() {
        root.clockAltMode = !root.clockAltMode;
    }

    // =========================================================================
    // 2. COMPOSITOR WORKSPACES / TAGS (Mango mmsg / Hyprland / Niri)
    // =========================================================================
    property string compositor: "mango"
    property bool mangoConnected: false
    property var monitorsState: ({})
    property var fallbackWorkspaces: [
        { index: 1, name: "1", is_active: true, is_urgent: false, client_count: 1 },
        { index: 2, name: "2", is_active: false, is_urgent: false, client_count: 0 },
        { index: 3, name: "3", is_active: false, is_urgent: false, client_count: 0 },
        { index: 4, name: "4", is_active: false, is_urgent: false, client_count: 0 },
        { index: 5, name: "5", is_active: false, is_urgent: false, client_count: 0 }
    ]

    function rawTagsForScreen(screenName) {
        const map = root.monitorsState;
        if (screenName && map[screenName] && map[screenName].tags) {
            return map[screenName].tags;
        }
        const keys = Object.keys(map);
        if (keys.length > 0 && map[keys[0]] && map[keys[0]].tags) {
            return map[keys[0]].tags;
        }
        return root.fallbackWorkspaces;
    }

    // Upstream Omarchy Workspaces logic: persistent slots 1..5 always shown,
    // plus any higher workspace (6..10) that is active, urgent, or occupied.
    function visibleWorkspacesForScreen(screenName) {
        const all = root.rawTagsForScreen(screenName);
        const out = [];
        for (let i = 0; i < all.length; i++) {
            const t = all[i];
            if (!t) continue;
            if (t.index <= 5 || t.is_active || t.is_urgent || Number(t.client_count || 0) > 0) {
                out.push(t);
            }
        }
        return out.length > 0 ? out : root.fallbackWorkspaces;
    }

    function switchWorkspace(index) {
        if (root.compositor === "mango") {
            Quickshell.execDetached(["mmsg", "dispatch", "view," + String(index) + ",0"]);
        } else if (root.compositor === "hyprland") {
            Quickshell.execDetached(["hyprctl", "dispatch", "workspace", String(index)]);
            wmPollTimer.restart();
        } else if (root.compositor === "niri") {
            Quickshell.execDetached(["niri", "msg", "action", "focus-workspace", String(index)]);
            wmPollTimer.restart();
        }
    }

    function toggleWorkspace(index) {
        if (root.compositor === "mango") {
            Quickshell.execDetached(["mmsg", "dispatch", "toggleview," + String(index) + ",0"]);
        } else {
            switchWorkspace(index);
        }
    }

    function stepWorkspace(screenName, step) {
        const shown = root.visibleWorkspacesForScreen(screenName);
        if (!shown || shown.length === 0) return;
        let activeIdx = 0;
        for (let i = 0; i < shown.length; i++) {
            if (shown[i].is_active) {
                activeIdx = i;
                break;
            }
        }
        const nextPos = Math.max(0, Math.min(shown.length - 1, activeIdx + step));
        if (nextPos !== activeIdx) {
            root.switchWorkspace(shown[nextPos].index);
        }
    }

    function _parseMangoMonitors(line) {
        if (!line) return;
        let obj = null;
        try {
            obj = JSON.parse(line);
        } catch (e) {
            return;
        }
        if (!obj || !Array.isArray(obj.monitors)) return;

        root.mangoConnected = true;
        const nextMap = {};

        for (let i = 0; i < obj.monitors.length; i++) {
            const m = obj.monitors[i];
            if (!m || !m.name) continue;
            const rawTags = Array.isArray(m.tags) ? m.tags : [];
            const formattedTags = [];
            for (let t = 0; t < rawTags.length; t++) {
                const tag = rawTags[t];
                formattedTags.push({
                    index: tag.index,
                    name: String(tag.index),
                    is_active: Boolean(tag.is_active),
                    is_urgent: Boolean(tag.is_urgent),
                    client_count: Number(tag.client_count || 0)
                });
            }
            nextMap[m.name] = {
                tags: formattedTags,
                layout: String(m.layout_symbol || "")
            };
        }

        root.monitorsState = nextMap;
    }

    Process {
        id: mangoMonitorsWatcher
        command: ["mmsg", "watch", "all-monitors"]
        running: root.compositor === "mango"
        stdout: SplitParser {
            onRead: function(data) {
                root._parseMangoMonitors(data);
            }
        }
        onExited: function(exitCode, exitStatus) {
            if (!root.mangoConnected && exitCode !== 0) {
                root.compositor = "wayland";
            } else if (root.compositor === "mango") {
                mangoReconnectTimer.restart();
            }
        }
    }

    Timer {
        id: mangoReconnectTimer
        interval: 2000
        repeat: false
        onTriggered: {
            if (root.compositor === "mango" && !mangoMonitorsWatcher.running) {
                mangoMonitorsWatcher.running = true;
            }
        }
    }

    Process {
        id: wmStatePoll
        command: root.compositor === "hyprland"
            ? ["sh", "-c", "hyprctl -j workspaces 2>/dev/null; echo '---WM_SEP---'; hyprctl -j activeworkspace 2>/dev/null"]
            : ["sh", "-c", "niri msg -j workspaces 2>/dev/null"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const parts = this.text.split("---WM_SEP---");
                try {
                    if (root.compositor === "hyprland" && parts.length >= 2) {
                        const wsList = JSON.parse(parts[0].trim() || "[]");
                        const activeWs = JSON.parse(parts[1].trim() || "{}");
                        const activeId = Number(activeWs.id || 1);
                        const byId = {};
                        for (let i = 0; i < wsList.length; i++) {
                            byId[wsList[i].id] = wsList[i];
                        }
                        const tags = [];
                        const maxId = Math.max(10, activeId);
                        for (let id = 1; id <= maxId; id++) {
                            const w = byId[id];
                            tags.push({
                                index: id,
                                name: String(id),
                                is_active: id === activeId,
                                is_urgent: false,
                                client_count: w ? Number(w.windows || 0) : 0
                            });
                        }
                        root.monitorsState = ({ "default": { tags: tags, layout: "" } });
                    } else if (root.compositor === "niri") {
                        const wsList = JSON.parse((parts[0] || "").trim() || "[]");
                        wsList.sort(function(a, b) { return (a.idx || 0) - (b.idx || 0); });
                        const byMon = {};
                        for (let i = 0; i < wsList.length; i++) {
                            const w = wsList[i];
                            const mon = w.output || "default";
                            if (!byMon[mon]) byMon[mon] = { tags: [], layout: "" };
                            byMon[mon].tags.push({
                                index: w.idx || (i + 1),
                                name: String(w.name || w.idx || (i + 1)),
                                is_active: Boolean(w.is_active || w.is_focused),
                                is_urgent: Boolean(w.is_urgent),
                                client_count: w.active_window_id ? 1 : 0
                            });
                        }
                        root.monitorsState = byMon;
                    }
                } catch (e) {}
            }
        }
    }

    Timer {
        id: wmPollTimer
        interval: 600
        running: root.compositor === "hyprland" || root.compositor === "niri"
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!wmStatePoll.running) wmStatePoll.running = true;
        }
    }

    // =========================================================================
    // 3. MEDIA / MPRIS & SCREEN RECORDING INDICATOR
    // =========================================================================
    property bool screenRecordingActive: false

    readonly property var activePlayer: {
        const list = Mpris.players.values;
        if (!list || list.length === 0) return null;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].playbackState === MprisPlaybackState.Playing) {
                return list[i];
            }
        }
        return list[0];
    }

    readonly property bool mediaPlaying: activePlayer !== null && activePlayer.playbackState === MprisPlaybackState.Playing
    readonly property bool mediaAvailable: activePlayer !== null && (activePlayer.trackTitle !== "" || activePlayer.identity !== "")
    readonly property string mediaTitle: activePlayer ? (activePlayer.trackTitle || activePlayer.identity || "Media") : ""
    readonly property string mediaArtist: activePlayer ? (activePlayer.trackArtist || "") : ""
    readonly property string mediaIdentity: activePlayer ? (activePlayer.identity || "") : ""

    function mediaToggle() {
        if (root.activePlayer && root.activePlayer.canTogglePlaying) {
            root.activePlayer.togglePlaying();
        } else {
            Quickshell.execDetached(["playerctl", "play-pause"]);
        }
    }

    function mediaNext() {
        if (root.activePlayer && root.activePlayer.canGoNext) {
            root.activePlayer.next();
        } else {
            Quickshell.execDetached(["playerctl", "next"]);
        }
    }

    function mediaPrev() {
        if (root.activePlayer && root.activePlayer.canGoPrevious) {
            root.activePlayer.previous();
        } else {
            Quickshell.execDetached(["playerctl", "previous"]);
        }
    }

    // =========================================================================
    // 4. AUDIO (Pipewire + wpctl)
    // =========================================================================
    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    property int _fallbackVol: 0
    property bool _fallbackMuted: false

    readonly property bool _pwAudioReady: Pipewire.defaultAudioSink !== null
        && Pipewire.defaultAudioSink.ready
        && Pipewire.defaultAudioSink.audio !== null
        && !isNaN(Pipewire.defaultAudioSink.audio.volume)

    readonly property int volumePercent: _pwAudioReady
        ? Math.round(Pipewire.defaultAudioSink.audio.volume * 100)
        : _fallbackVol

    readonly property bool volumeMuted: _pwAudioReady
        ? Pipewire.defaultAudioSink.audio.muted
        : _fallbackMuted

    readonly property string audioSinkDescription: (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.description)
        ? Pipewire.defaultAudioSink.description
        : "Default Output"

    Process {
        id: wpctlPollProc
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const out = this.text.trim();
                const m = out.match(/Volume:\s*([0-9.]+)/);
                if (m) {
                    root._fallbackVol = Math.round(parseFloat(m[1]) * 100);
                }
                root._fallbackMuted = out.indexOf("MUTED") !== -1;
            }
        }
    }

    function adjustVolume(deltaPercent) {
        const sign = deltaPercent >= 0 ? "+" : "-";
        const amt = Math.abs(deltaPercent) + "%";
        if (deltaPercent >= 0) {
            Quickshell.execDetached(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", amt + sign]);
        } else {
            Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", amt + sign]);
        }
        audioRefreshTimer.restart();
    }

    function toggleMute() {
        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
        audioRefreshTimer.restart();
    }

    function openAudioMixer() {
        Quickshell.execDetached(["pavucontrol"]);
    }

    Timer {
        id: audioRefreshTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (!wpctlPollProc.running) wpctlPollProc.running = true;
        }
    }

    // =========================================================================
    // 5. BACKLIGHT BRIGHTNESS (brightnessctl)
    // =========================================================================
    property bool brightnessAvailable: false
    property int brightnessPercent: 100
    property string brightnessDevice: ""

    Process {
        id: brightnessPollProc
        command: ["brightnessctl", "--class=backlight", "-m"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const line = this.text.trim().split("\n")[0] || "";
                const cols = line.split(",");
                if (cols.length >= 4 && cols[1] === "backlight") {
                    root.brightnessDevice = cols[0];
                    const pct = parseInt(cols[3].replace("%", ""), 10);
                    if (!isNaN(pct)) {
                        root.brightnessPercent = pct;
                        root.brightnessAvailable = true;
                    }
                } else {
                    root.brightnessAvailable = false;
                }
            }
        }
        onExited: function(code, status) {
            if (code !== 0) root.brightnessAvailable = false;
        }
    }

    function adjustBrightness(deltaPercent) {
        if (!root.brightnessAvailable) return;
        const amt = Math.abs(deltaPercent);
        if (deltaPercent >= 0) {
            Quickshell.execDetached(["brightnessctl", "--class=backlight", "set", "+" + amt + "%"]);
        } else {
            Quickshell.execDetached(["brightnessctl", "--class=backlight", "set", amt + "%-", "--min-value=1"]);
        }
        brightnessRefreshTimer.restart();
    }

    Timer {
        id: brightnessRefreshTimer
        interval: 90
        repeat: false
        onTriggered: {
            if (!brightnessPollProc.running) brightnessPollProc.running = true;
        }
    }

    // =========================================================================
    // 6. BATTERY, CPU, RAM & RECORDING CHECK
    // =========================================================================
    property bool batteryAvailable: false
    property int batteryPercent: 100
    property string batteryStatus: "Full"
    property bool batteryCharging: false
    property bool batteryPlugged: false
    property string batteryWatts: ""
    property string batteryName: ""

    property int cpuPercent: 0
    property int ramPercent: 0
    property string ramUsedGiB: "0.0"
    property string ramTotalGiB: "0.0"
    property double _prevCpuIdle: 0
    property double _prevCpuTotal: 0

    Process {
        id: fastSysPollProc
        command: [
            "sh", "-c",
            "head -n 1 /proc/stat; " +
            "grep -E '^(MemTotal|MemAvailable):' /proc/meminfo; " +
            "echo '---BAT---'; " +
            "for b in /sys/class/power_supply/BAT*; do " +
            "  [ -d \"$b\" ] || continue; " +
            "  echo \"NAME=$(basename \"$b\")\"; " +
            "  echo \"CAP=$(cat \"$b/capacity\" 2>/dev/null)\"; " +
            "  echo \"STAT=$(cat \"$b/status\" 2>/dev/null)\"; " +
            "  echo \"POW=$(cat \"$b/power_now\" 2>/dev/null || cat \"$b/current_now\" 2>/dev/null)\"; " +
            "  break; " +
            "done; " +
            "for a in /sys/class/power_supply/ADP* /sys/class/power_supply/AC* /sys/class/power_supply/ACAD*; do " +
            "  [ -f \"$a/online\" ] || continue; " +
            "  echo \"AC=$(cat \"$a/online\" 2>/dev/null)\"; " +
            "  break; " +
            "done; " +
            "if pgrep -x 'wf-recorder|wl-screenrec|gpu-screen-recorder' >/dev/null 2>&1; then echo 'REC=1'; else echo 'REC=0'; fi"
        ]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const sections = this.text.split("---BAT---");
                const procPart = sections[0] || "";
                const batPart = sections[1] || "";

                const lines = procPart.trim().split("\n");
                let memTotalKb = 0;
                let memAvailKb = 0;

                for (let i = 0; i < lines.length; i++) {
                    const ln = lines[i].trim();
                    if (ln.indexOf("cpu ") === 0) {
                        const parts = ln.split(/\s+/);
                        let total = 0;
                        for (let j = 1; j < parts.length; j++) {
                            total += parseFloat(parts[j]) || 0;
                        }
                        const idle = (parseFloat(parts[4]) || 0) + (parseFloat(parts[5]) || 0);
                        if (root._prevCpuTotal > 0 && total > root._prevCpuTotal) {
                            const dTotal = total - root._prevCpuTotal;
                            const dIdle = idle - root._prevCpuIdle;
                            root.cpuPercent = Math.max(0, Math.min(100, Math.round(((dTotal - dIdle) / dTotal) * 100)));
                        }
                        root._prevCpuTotal = total;
                        root._prevCpuIdle = idle;
                    } else if (ln.indexOf("MemTotal:") === 0) {
                        memTotalKb = parseFloat(ln.split(/\s+/)[1]) || 0;
                    } else if (ln.indexOf("MemAvailable:") === 0) {
                        memAvailKb = parseFloat(ln.split(/\s+/)[1]) || 0;
                    }
                }

                if (memTotalKb > 0) {
                    const usedKb = Math.max(0, memTotalKb - memAvailKb);
                    root.ramPercent = Math.round((usedKb / memTotalKb) * 100);
                    root.ramUsedGiB = (usedKb / 1048576).toFixed(1);
                    root.ramTotalGiB = (memTotalKb / 1048576).toFixed(1);
                }

                const bLines = batPart.trim().split("\n");
                let bName = "";
                let bCap = -1;
                let bStat = "";
                let bPow = 0;
                let acOnline = false;
                let rec = false;

                for (let i = 0; i < bLines.length; i++) {
                    const bl = bLines[i].trim();
                    if (bl.indexOf("NAME=") === 0) bName = bl.slice(5);
                    else if (bl.indexOf("CAP=") === 0) bCap = parseInt(bl.slice(4), 10);
                    else if (bl.indexOf("STAT=") === 0) bStat = bl.slice(5);
                    else if (bl.indexOf("POW=") === 0) bPow = parseFloat(bl.slice(4)) || 0;
                    else if (bl.indexOf("AC=") === 0) acOnline = bl.slice(3) === "1";
                    else if (bl.indexOf("REC=") === 0) rec = bl.slice(4) === "1";
                }

                root.screenRecordingActive = rec;

                if (bName !== "" && !isNaN(bCap) && bCap >= 0) {
                    root.batteryAvailable = true;
                    root.batteryName = bName;
                    root.batteryPercent = Math.min(100, Math.max(0, bCap));
                    root.batteryStatus = bStat || "Unknown";
                    root.batteryCharging = (bStat === "Charging");
                    root.batteryPlugged = acOnline || bStat === "Charging" || bStat === "Full" || bStat === "Not charging";
                    root.batteryWatts = bPow > 100000 ? (bPow / 1000000).toFixed(1) + "W" : "";
                } else {
                    root.batteryAvailable = false;
                }
            }
        }
    }

    // =========================================================================
    // 7. NETWORK / WI-FI (nmcli) & TAILSCALE
    // =========================================================================
    property bool netConnected: false
    property string netType: "none"
    property string netSsid: ""
    property int netSignal: 0
    property string netDevice: ""
    property string netIp: ""

    property bool tailscaleRunning: false
    property string tailscaleIp: ""
    property string tailscaleHost: ""
    property int tailscalePeersOnline: 0

    Process {
        id: netPollProc
        command: [
            "sh", "-c",
            "nmcli -t -f TYPE,STATE,CONNECTION,DEVICE device status 2>/dev/null; " +
            "echo '---WIFI---'; " +
            "nmcli -t -f ACTIVE,SIGNAL,SSID dev wifi 2>/dev/null | grep '^yes:' | head -n 1; " +
            "echo '---IP---'; " +
            "ip -4 -o addr show scope global 2>/dev/null | awk '!/tailscale|docker|br-|veth/ {print $2, $4; exit}'; " +
            "echo '---TS---'; " +
            "tailscale status --json 2>/dev/null"
        ]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const raw = this.text;
                const s1 = raw.split("---WIFI---");
                const devPart = s1[0] || "";
                const s2 = (s1[1] || "").split("---IP---");
                const wifiPart = (s2[0] || "").trim();
                const s3 = (s2[1] || "").split("---TS---");
                const ipPart = (s3[0] || "").trim();
                const tsPart = (s3[1] || "").trim();

                let foundType = "none";
                let foundName = "";
                let foundDev = "";

                const devLines = devPart.trim().split("\n");
                for (let i = 0; i < devLines.length; i++) {
                    const dl = devLines[i].trim();
                    if (!dl) continue;
                    const parts = dl.split(":");
                    if (parts.length >= 4) {
                        const dtype = parts[0];
                        const dstate = parts[1];
                        const dconn = parts[2];
                        const ddev = parts[3];
                        if (dtype === "ethernet" && dstate === "connected") {
                            foundType = "ethernet";
                            foundName = dconn || "Wired";
                            foundDev = ddev;
                            break;
                        } else if (dtype === "wifi" && dstate === "connected" && foundType === "none") {
                            foundType = "wifi";
                            foundName = dconn || "Wi-Fi";
                            foundDev = ddev;
                        }
                    }
                }

                root.netConnected = (foundType !== "none");
                root.netType = foundType;
                root.netSsid = foundName;
                root.netDevice = foundDev;

                if (foundType === "wifi" && wifiPart.indexOf("yes:") === 0) {
                    const wp = wifiPart.split(":");
                    if (wp.length >= 2) {
                        root.netSignal = parseInt(wp[1], 10) || 0;
                    }
                    if (wp.length >= 3 && wp.slice(2).join(":")) {
                        root.netSsid = wp.slice(2).join(":");
                    }
                } else if (foundType !== "wifi") {
                    root.netSignal = 0;
                }

                if (ipPart) {
                    const ipCols = ipPart.split(/\s+/);
                    root.netIp = (ipCols[1] || "").split("/")[0] || "";
                } else {
                    root.netIp = "";
                }

                if (tsPart.length > 0 && tsPart[0] === "{") {
                    try {
                        const ts = JSON.parse(tsPart);
                        root.tailscaleRunning = (ts.BackendState === "Running");
                        if (ts.TailscaleIPs && ts.TailscaleIPs.length > 0) {
                            root.tailscaleIp = String(ts.TailscaleIPs[0]);
                        } else {
                            root.tailscaleIp = "";
                        }
                        root.tailscaleHost = (ts.Self && ts.Self.HostName) ? String(ts.Self.HostName) : "";
                        let onlineCount = 0;
                        if (ts.Peer && typeof ts.Peer === "object") {
                            const pKeys = Object.keys(ts.Peer);
                            for (let k = 0; k < pKeys.length; k++) {
                                if (ts.Peer[pKeys[k]] && ts.Peer[pKeys[k]].Online) {
                                    onlineCount++;
                                }
                            }
                        }
                        root.tailscalePeersOnline = onlineCount;
                    } catch (e) {
                        root.tailscaleRunning = false;
                    }
                } else {
                    root.tailscaleRunning = false;
                }
            }
        }
    }

    // =========================================================================
    // 8. BLUETOOTH (Quickshell.Bluetooth live DBus)
    // =========================================================================
    readonly property bool btAvailable: Bluetooth.defaultAdapter !== null
    readonly property bool btEnabled: Bluetooth.defaultAdapter !== null && Bluetooth.defaultAdapter.enabled
    readonly property string btAdapterName: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.name : "Bluetooth"
    readonly property var btConnectedDevices: {
        const devs = Bluetooth.devices.values;
        const out = [];
        if (!devs) return out;
        for (let i = 0; i < devs.length; i++) {
            if (devs[i] && devs[i].connected) out.push(devs[i]);
        }
        return out;
    }
    readonly property int btConnectedCount: btConnectedDevices.length
    readonly property string btConnectedSummary: {
        if (btConnectedDevices.length === 0) return "";
        const names = [];
        for (let i = 0; i < btConnectedDevices.length; i++) {
            const d = btConnectedDevices[i];
            let label = d.name || d.deviceName || d.address;
            if (d.batteryAvailable && d.battery >= 0) {
                const pct = d.battery <= 1.0 ? Math.round(d.battery * 100) : Math.round(d.battery);
                label += " (" + pct + "%)";
            }
            names.push(label);
        }
        return names.join("\n");
    }

    // =========================================================================
    // 9. ACTIONS & LAUNCHERS
    // =========================================================================
    function openControlMenu() {
        Quickshell.execDetached([
            "sh", "-c",
            "if pgrep -x rofi >/dev/null 2>&1; then pkill -x rofi; elif [ -x \"$HOME/.local/bin/omarchy-menu\" ]; then \"$HOME/.local/bin/omarchy-menu\"; else rofi -show drun; fi"
        ]);
    }

    function openAppLauncher() {
        Quickshell.execDetached(["sh", "-c", "pkill -x rofi || rofi -show drun"]);
    }

    function openThemeMenu() {
        Quickshell.execDetached(["sh", "-c", "if [ -x \"$HOME/.local/bin/omarchy-theme\" ]; then \"$HOME/.local/bin/omarchy-theme\" menu; fi"]);
    }

    function cycleNextTheme() {
        Quickshell.execDetached(["sh", "-c", "if [ -x \"$HOME/.local/bin/omarchy-theme\" ]; then \"$HOME/.local/bin/omarchy-theme\" next; fi"]);
    }

    function openWallpaperMenu() {
        Quickshell.execDetached(["sh", "-c", "if [ -x \"$HOME/.local/bin/omarchy-wallpaper\" ]; then \"$HOME/.local/bin/omarchy-wallpaper\" menu; elif command -v waypaper >/dev/null 2>&1; then waypaper; fi"]);
    }

    function openNetworkTui() {
        Quickshell.execDetached(["kitty", "--", "impala"]);
    }

    function openBluetoothTui() {
        Quickshell.execDetached(["kitty", "--", "bluetui"]);
    }

    function openSystemMonitor() {
        Quickshell.execDetached(["kitty", "--", "btop"]);
    }

    function openPowerMenu() {
        Quickshell.execDetached([
            "sh", "-c",
            "if [ -x \"$HOME/.config/rofi/powermenu.sh\" ]; then \"$HOME/.config/rofi/powermenu.sh\"; elif command -v wlogout >/dev/null 2>&1; then wlogout; fi"
        ]);
    }

    function lockScreen() {
        Quickshell.execDetached(["hyprlock"]);
    }

    function copyTailscaleIp() {
        if (root.tailscaleIp !== "") {
            Quickshell.clipboardText = root.tailscaleIp;
            Quickshell.execDetached(["sh", "-c", "command -v notify-send >/dev/null 2>&1 && notify-send -i nix-snowflake 'Tailscale' 'Copied IP: " + root.tailscaleIp + "'"]);
        }
    }

    // =========================================================================
    // 10. TIMERS & STARTUP
    // =========================================================================
    Timer {
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!fastSysPollProc.running) fastSysPollProc.running = true;
        }
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!netPollProc.running) netPollProc.running = true;
            if (!brightnessPollProc.running) brightnessPollProc.running = true;
            if (!wpctlPollProc.running) wpctlPollProc.running = true;
        }
    }

    Component.onCompleted: {
        const hyprSig = String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "");
        const niriSock = String(Quickshell.env("NIRI_SOCKET") || "");
        if (hyprSig !== "") {
            root.compositor = "hyprland";
        } else if (niriSock !== "") {
            root.compositor = "niri";
        } else {
            root.compositor = "mango";
        }
    }
}
