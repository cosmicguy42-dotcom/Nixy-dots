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

    readonly property string homeDir: String(Quickshell.env("HOME") || "")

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
    // 2. BAR VISIBILITY STATE & IPC (`IpcHandler { target: "bar" }`)
    // =========================================================================
    property bool barVisible: true

    function _syncBarOffFile(vis) {
        if (vis) {
            Quickshell.execDetached(["sh", "-c", "rm -f \"$HOME/.local/state/omarchy/toggles/bar-off\""]);
        } else {
            Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.local/state/omarchy/toggles\" && : > \"$HOME/.local/state/omarchy/toggles/bar-off\""]);
        }
    }

    IpcHandler {
        target: "bar"

        function toggleVisible(): string {
            root.barVisible = !root.barVisible;
            root._syncBarOffFile(root.barVisible);
            return root.barVisible ? "visible" : "hidden";
        }

        function setVisible(mode: string): string {
            const m = String(mode || "").trim().toLowerCase();
            if (m === "toggle") {
                root.barVisible = !root.barVisible;
            } else if (m === "false" || m === "0" || m === "hide" || m === "off" || m === "hidden") {
                root.barVisible = false;
            } else {
                root.barVisible = true;
            }
            root._syncBarOffFile(root.barVisible);
            return root.barVisible ? "visible" : "hidden";
        }

        function status(): string {
            return JSON.stringify({ visible: root.barVisible });
        }
    }

    // =========================================================================
    // 3. NATIVE OSD OVERLAY STATE & IPC (`IpcHandler { target: "osd" }`)
    // =========================================================================
    property bool osdVisible: false
    property string osdIconKey: "info"
    property string osdGlyph: "\uf313"
    property bool osdIsMuted: false
    property string osdMessage: ""
    property bool osdHasValue: false
    property real osdValue: 0
    property real osdMax: 100
    property int osdPercent: 0

    function _resolveOsdGlyph(iconName, pct) {
        const k = String(iconName || "").trim();
        const kl = k.toLowerCase();
        if (kl === "volume-muted" || kl === "muted") return "";
        if (kl === "volume-low") return "";
        if (kl === "volume-medium") return "";
        if (kl === "volume-high" || kl === "volume") {
            if (pct !== null && pct <= 0) return "";
            if (pct !== null && pct < 34) return "";
            if (pct !== null && pct < 67) return "";
            return "";
        }
        if (kl === "brightness" || kl === "display") {
            if (pct !== null && pct < 35) return "󰃞";
            if (pct !== null && pct < 75) return "󰃟";
            return "󰃠";
        }
        if (kl === "keyboard" || kl === "kbd") return "󰌌";
        if (kl === "microphone" || kl === "mic") return "󰍬";
        if (kl === "microphone-muted" || kl === "mic-muted") return "󰍭";
        if (kl === "power-profile-power-saver" || kl === "power-saver") return "󰌪";
        if (kl === "power-profile-balanced" || kl === "balanced") return "󰊚";
        if (kl === "power-profile-performance" || kl === "performance") return "󰓅";
        if (kl.indexOf("nightlight") === 0) return "󰔎";
        if (kl === "stay-awake" || kl === "idle") return "";
        if (kl.indexOf("dnd") === 0) return "󰂛";
        if (kl === "gaps" || kl === "zen") return "";
        if (kl === "nixos" || kl === "info" || k === "") return "\uf313";
        if (k.codePointAt(0) > 127) return k;
        return "\uf313";
    }

    function showOsd(iconKey, message, value, maxVal, durationMs) {
        const hasVal = (value !== undefined && value !== null && String(value).trim() !== "" && isFinite(Number(value)));
        const mx = (maxVal !== undefined && maxVal !== null && Number(maxVal) > 0) ? Number(maxVal) : 100;
        const val = hasVal ? Math.max(0, Math.min(mx, Number(value))) : 0;
        const pct = hasVal ? Math.round((val / mx) * 100) : null;
        const kl = String(iconKey || "").trim().toLowerCase();

        root.osdIconKey = String(iconKey || "info");
        root.osdHasValue = hasVal;
        root.osdMax = mx;
        root.osdValue = val;
        root.osdPercent = pct !== null ? pct : 0;
        root.osdMessage = String(message || "").trim();
        root.osdIsMuted = (kl === "volume-muted" || kl === "muted" || kl === "microphone-muted" || kl === "mic-muted");
        root.osdGlyph = root._resolveOsdGlyph(iconKey, pct);

        const dur = (durationMs !== undefined && Number(durationMs) > 0) ? Math.round(Number(durationMs)) : 1200;
        osdHideTimer.interval = dur;
        osdHideTimer.restart();
        root.osdVisible = true;
    }

    function showOsdPayload(payloadJson) {
        if (!payloadJson || typeof payloadJson !== "string") return "invalid";
        let obj = null;
        try {
            obj = JSON.parse(payloadJson);
        } catch (e) {
            root.showOsd("info", payloadJson, null, 100, 1200);
            return "shown";
        }
        if (!obj || typeof obj !== "object") return "invalid";
        root.showOsd(obj.icon, obj.message, obj.value, obj.max, obj.duration);
        return "shown";
    }

    Timer {
        id: osdHideTimer
        interval: 1200
        repeat: false
        onTriggered: {
            root.osdVisible = false;
        }
    }

    IpcHandler {
        target: "osd"

        function show(payloadJson: string): string {
            return root.showOsdPayload(payloadJson);
        }

        function trigger(payloadJson: string): string {
            return root.showOsdPayload(payloadJson);
        }

        function close(): string {
            osdHideTimer.stop();
            root.osdVisible = false;
            return "closed";
        }

        function state(): string {
            return JSON.stringify({
                visible: root.osdVisible,
                icon: root.osdIconKey,
                glyph: root.osdGlyph,
                message: root.osdMessage,
                hasValue: root.osdHasValue,
                value: root.osdValue,
                max: root.osdMax,
                percent: root.osdPercent
            });
        }
    }

    // =========================================================================
    // 4. COMPOSITOR WORKSPACES / TAGS & KEYBOARD LAYOUT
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

    property bool kbMultiLayout: false
    property string kbShortCode: "US"
    property string kbFullName: "English (US)"

    function _formatKbCode(name) {
        const s = String(name || "").trim();
        if (s === "") return "US";
        const low = s.toLowerCase();
        if (low.indexOf("french") !== -1 || low === "fr" || low.indexOf("azerty") !== -1) return "FR";
        if (low.indexOf("english") !== -1 || low === "us" || low === "en") return "US";
        if (low.indexOf("german") !== -1 || low === "de") return "DE";
        if (low.indexOf("spanish") !== -1 || low === "es") return "ES";
        if (low.indexOf("italian") !== -1 || low === "it") return "IT";
        if (low.indexOf("portuguese") !== -1 || low === "pt") return "PT";
        if (low.indexOf("russian") !== -1 || low === "ru") return "RU";
        if (low.indexOf("japanese") !== -1 || low === "jp" || low === "ja") return "JP";
        const alpha = s.replace(/[^A-Za-z]/g, "").slice(0, 2).toUpperCase();
        return alpha.length === 2 ? alpha : "US";
    }

    function switchKeyboardLayout() {
        if (root.compositor === "hyprland") {
            Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]);
            wmPollTimer.restart();
            kbRefreshTimer.restart();
        } else if (root.compositor === "mango") {
            Quickshell.execDetached(["mmsg", "dispatch", "switch_keyboard_layout,0"]);
        } else if (root.compositor === "niri") {
            Quickshell.execDetached(["niri", "msg", "action", "switch-layout", "next"]);
            wmPollTimer.restart();
        }
    }

    Timer {
        id: kbRefreshTimer
        interval: 80
        repeat: false
        onTriggered: {
            if (!wmStatePoll.running) wmStatePoll.running = true;
        }
    }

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
            if (m.keyboardlayout) {
                root.kbFullName = String(m.keyboardlayout);
                root.kbShortCode = root._formatKbCode(m.keyboardlayout);
            }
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
            ? ["sh", "-c", "hyprctl -j workspaces 2>/dev/null; echo '---WM_SEP---'; hyprctl -j activeworkspace 2>/dev/null; echo '---WM_SEP---'; hyprctl -j devices 2>/dev/null"]
            : ["sh", "-c", "niri msg -j workspaces 2>/dev/null; echo '---WM_SEP---'; niri msg -j keyboard-layouts 2>/dev/null"]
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

                        if (parts.length >= 3 && parts[2].trim() !== "") {
                            const devs = JSON.parse(parts[2].trim() || "{}");
                            const kbs = Array.isArray(devs.keyboards) ? devs.keyboards : [];
                            let chosenKb = null;
                            for (let k = 0; k < kbs.length; k++) {
                                if (kbs[k] && kbs[k].main) { chosenKb = kbs[k]; break; }
                            }
                            if (!chosenKb && kbs.length > 0) chosenKb = kbs[0];
                            if (chosenKb) {
                                const layouts = String(chosenKb.layout || "").split(",").filter(function(x) { return x.trim() !== ""; });
                                root.kbMultiLayout = layouts.length > 1;
                                root.kbFullName = String(chosenKb.active_keymap || layouts[0] || "US");
                                root.kbShortCode = root._formatKbCode(root.kbFullName);
                            }
                        }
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
                        if (parts.length >= 2 && parts[1].trim() !== "") {
                            const kl = JSON.parse(parts[1].trim() || "{}");
                            const names = Array.isArray(kl.names) ? kl.names : [];
                            root.kbMultiLayout = names.length > 1;
                            const curIdx = Number(kl.current_idx || 0);
                            if (names[curIdx]) {
                                root.kbFullName = String(names[curIdx]);
                                root.kbShortCode = root._formatKbCode(root.kbFullName);
                            }
                        }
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
    // 5. ACTIVE-STATE INDICATORS & `IpcHandler { target: "indicators" }`
    // =========================================================================
    property bool screenRecordingActive: false
    property bool stayAwakeActive: false
    property bool nightlightActive: false
    property bool dndActive: false

    property bool _indicatorsQueued: false

    function refreshIndicatorsNow() {
        if (indicatorsPollProc.running) {
            root._indicatorsQueued = true;
            return;
        }
        indicatorsPollProc.running = true;
    }

    Process {
        id: indicatorsPollProc
        command: [
            "sh", "-c",
            "ST=\"$HOME/.local/state/omarchy\"; " +
            "if pgrep -x 'wf-recorder|wl-screenrec|gpu-screen-recorder' >/dev/null 2>&1; then echo 'REC=1'; else echo 'REC=0'; fi; " +
            "if [ -e \"$ST/indicators/stay-awake\" ]; then echo 'AWAKE=1'; else echo 'AWAKE=0'; fi; " +
            "if [ -e \"$ST/indicators/nightlight\" ]; then echo 'NL=1'; else echo 'NL=0'; fi; " +
            "if [ -e \"$ST/indicators/dnd\" ] || [ \"$(dunstctl is-paused 2>/dev/null || echo false)\" = 'true' ]; then echo 'DND=1'; else echo 'DND=0'; fi; " +
            "if [ -e \"$ST/toggles/bar-off\" ]; then echo 'BAROFF=1'; else echo 'BAROFF=0'; fi; " +
            "wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null | sed 's/^/MIC=/'; " +
            "if [ -f \"$HOME/.config/mango/config.conf\" ] && grep -qE '^xkb_rules_layout=.*,.*' \"$HOME/.config/mango/config.conf\" 2>/dev/null; then echo 'MANGO_KB_MULTI=1'; fi"
        ]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const lines = this.text.trim().split("\n");
                let mangoMulti = false;
                for (let i = 0; i < lines.length; i++) {
                    const ln = lines[i].trim();
                    if (ln === "REC=1") root.screenRecordingActive = true;
                    else if (ln === "REC=0") root.screenRecordingActive = false;
                    else if (ln === "AWAKE=1") root.stayAwakeActive = true;
                    else if (ln === "AWAKE=0") root.stayAwakeActive = false;
                    else if (ln === "NL=1") root.nightlightActive = true;
                    else if (ln === "NL=0") root.nightlightActive = false;
                    else if (ln === "DND=1") root.dndActive = true;
                    else if (ln === "DND=0") root.dndActive = false;
                    else if (ln === "BAROFF=1") root.barVisible = false;
                    else if (ln === "BAROFF=0") root.barVisible = true;
                    else if (ln.indexOf("MIC=") === 0) {
                        const mStr = ln.slice(4);
                        root._fallbackMicMuted = (mStr.indexOf("MUTED") !== -1);
                    } else if (ln === "MANGO_KB_MULTI=1") {
                        mangoMulti = true;
                    }
                }
                if (root.compositor === "mango") {
                    root.kbMultiLayout = mangoMulti;
                }
            }
        }
        onExited: {
            if (root._indicatorsQueued) {
                root._indicatorsQueued = false;
                indicatorsPollProc.running = true;
            }
        }
    }

    IpcHandler {
        target: "indicators"

        function refresh(): string {
            root.refreshIndicatorsNow();
            return "refreshed";
        }
    }

    function toggleScreenRecord() {
        Quickshell.execDetached(["sh", "-c", "if command -v omarchy-screenrecord >/dev/null 2>&1; then omarchy-screenrecord; fi"]);
    }

    function toggleStayAwake() {
        Quickshell.execDetached(["sh", "-c", "if command -v omarchy-toggle-idle >/dev/null 2>&1; then omarchy-toggle-idle; fi"]);
    }

    function toggleNightlight() {
        Quickshell.execDetached(["sh", "-c", "if command -v omarchy-toggle-nightlight >/dev/null 2>&1; then omarchy-toggle-nightlight; fi"]);
    }

    function toggleDnd() {
        Quickshell.execDetached(["sh", "-c", "if command -v omarchy-toggle-dnd >/dev/null 2>&1; then omarchy-toggle-dnd; fi"]);
    }

    // =========================================================================
    // 6. MEDIA / MPRIS
    // =========================================================================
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
    // 7. AUDIO OUTPUT & MICROPHONE INPUT (Pipewire + wpctl)
    // =========================================================================
    PwObjectTracker {
        objects: {
            const list = [];
            if (Pipewire.defaultAudioSink) list.push(Pipewire.defaultAudioSink);
            if (Pipewire.defaultAudioSource) list.push(Pipewire.defaultAudioSource);
            return list;
        }
    }

    property int _fallbackVol: 0
    property bool _fallbackMuted: false
    property bool _fallbackMicMuted: false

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

    readonly property bool _pwMicReady: Pipewire.defaultAudioSource !== null
        && Pipewire.defaultAudioSource.ready
        && Pipewire.defaultAudioSource.audio !== null

    readonly property bool micMuted: _pwMicReady
        ? Pipewire.defaultAudioSource.audio.muted
        : _fallbackMicMuted

    readonly property bool micRecording: {
        if (!Pipewire.linkGroups) return false;
        const groups = Pipewire.linkGroups.values;
        if (!groups) return false;
        for (let i = 0; i < groups.length; i++) {
            const g = groups[i];
            if (!g || !g.source || !g.target) continue;
            if (!g.source.isSink && !g.source.isStream && g.target.isStream && !g.target.isSink) {
                return true;
            }
        }
        return false;
    }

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
        const d = (deltaPercent === undefined || deltaPercent === 0) ? 1 : deltaPercent;
        const sign = d >= 0 ? "+" : "-";
        const amt = Math.abs(d);
        const subcmd = amt === 1 ? (d >= 0 ? "raise" : "lower") : (d >= 0 ? ("+" + amt) : ("-" + amt));
        Quickshell.execDetached([
            "sh", "-c",
            "if command -v omarchy-audio-volume >/dev/null 2>&1; then omarchy-audio-volume " + subcmd + "; else wpctl set-volume " + (d >= 0 ? "-l 1.0 " : "") + "@DEFAULT_AUDIO_SINK@ " + amt + "%" + sign + "; fi"
        ]);
        audioRefreshTimer.restart();
    }

    function toggleMute() {
        Quickshell.execDetached([
            "sh", "-c",
            "if command -v omarchy-audio-volume >/dev/null 2>&1; then omarchy-audio-volume mute-toggle; else wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle; fi"
        ]);
        audioRefreshTimer.restart();
    }

    function toggleMicMute() {
        Quickshell.execDetached([
            "sh", "-c",
            "if command -v omarchy-audio-volume >/dev/null 2>&1; then omarchy-audio-volume mic-mute; else wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle; fi"
        ]);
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
            root.refreshIndicatorsNow();
        }
    }

    // =========================================================================
    // 8. BACKLIGHT BRIGHTNESS (brightnessctl)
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
        Quickshell.execDetached([
            "sh", "-c",
            "if command -v omarchy-brightness >/dev/null 2>&1; then omarchy-brightness " + (deltaPercent >= 0 ? ("+" + amt + "%") : (amt + "%-")) + "; else brightnessctl --class=backlight set " + (deltaPercent >= 0 ? ("+" + amt + "%") : (amt + "%- --min-value=1")) + "; fi"
        ]);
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
    // 9. BATTERY, CPU & RAM
    // =========================================================================
    property bool batteryAvailable: false
    property int batteryPercent: 100
    property string batteryStatus: "Full"
    property bool batteryCharging: false
    property bool batteryPlugged: false
    property string batteryWatts: ""
    property string batteryName: ""

    property int cpuPercent: 0
    property int cpuCores: 1
    property string cpuLoadAvg: "0.00 · 0.00 · 0.00"
    property int ramPercent: 0
    property string ramUsedGiB: "0.0"
    property string ramTotalGiB: "0.0"
    property double _prevCpuIdle: 0
    property double _prevCpuTotal: 0

    Process {
        id: fastSysPollProc
        command: [
            "sh", "-c",
            "grep -E '^cpu[0-9]* ' /proc/stat; " +
            "echo '---LOAD---'; " +
            "cut -d' ' -f1-3 /proc/loadavg 2>/dev/null; " +
            "echo '---MEM---'; " +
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
            "done"
        ]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const batSplit = this.text.split("---BAT---");
                const sysPart = batSplit[0] || "";
                const batPart = batSplit[1] || "";

                const loadSplit = sysPart.split("---LOAD---");
                const statPart = loadSplit[0] || "";
                const memSplit = (loadSplit[1] || "").split("---MEM---");
                const loadPart = (memSplit[0] || "").trim();
                const memPart = memSplit[1] || "";

                const statLines = statPart.trim().split("\n");
                let coreCount = 0;
                for (let i = 0; i < statLines.length; i++) {
                    const ln = statLines[i].trim();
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
                    } else if (/^cpu[0-9]+\s/.test(ln)) {
                        coreCount += 1;
                    }
                }
                if (coreCount > 0) {
                    root.cpuCores = coreCount;
                }

                if (loadPart !== "") {
                    const lp = loadPart.split(/\s+/);
                    if (lp.length >= 3) {
                        root.cpuLoadAvg = lp[0] + " · " + lp[1] + " · " + lp[2];
                    }
                }

                const memLines = memPart.trim().split("\n");
                let memTotalKb = 0;
                let memAvailKb = 0;
                for (let i = 0; i < memLines.length; i++) {
                    const ln = memLines[i].trim();
                    if (ln.indexOf("MemTotal:") === 0) {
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

                for (let i = 0; i < bLines.length; i++) {
                    const bl = bLines[i].trim();
                    if (bl.indexOf("NAME=") === 0) bName = bl.slice(5);
                    else if (bl.indexOf("CAP=") === 0) bCap = parseInt(bl.slice(4), 10);
                    else if (bl.indexOf("STAT=") === 0) bStat = bl.slice(5);
                    else if (bl.indexOf("POW=") === 0) bPow = parseFloat(bl.slice(4)) || 0;
                    else if (bl.indexOf("AC=") === 0) acOnline = bl.slice(3) === "1";
                }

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
    // 10. NETWORK / WI-FI (nmcli) & TAILSCALE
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
    // 11. BLUETOOTH (Quickshell.Bluetooth live DBus)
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
    // 12. ACTIONS & FLOATING TUI LAUNCHERS
    // =========================================================================
    function openControlMenu() {
        Quickshell.execDetached([
            "sh", "-c",
            "if pgrep -x rofi >/dev/null 2>&1; then pkill -x rofi; elif command -v omarchy-menu >/dev/null 2>&1; then omarchy-menu; else rofi -show drun; fi"
        ]);
    }

    function openAppLauncher() {
        Quickshell.execDetached(["sh", "-c", "pkill -x rofi || rofi -show drun"]);
    }

    function openThemeMenu() {
        Quickshell.execDetached(["sh", "-c", "if command -v omarchy-theme >/dev/null 2>&1; then omarchy-theme menu; fi"]);
    }

    function cycleNextTheme() {
        Quickshell.execDetached(["sh", "-c", "if command -v omarchy-theme >/dev/null 2>&1; then omarchy-theme next; fi"]);
    }

    function openWallpaperMenu() {
        Quickshell.execDetached(["sh", "-c", "if command -v omarchy-wallpaper >/dev/null 2>&1; then omarchy-wallpaper menu; elif command -v waypaper >/dev/null 2>&1; then waypaper; fi"]);
    }

    function openNetworkTui() {
        Quickshell.execDetached(["kitty", "--class", "floating-tui", "-e", "impala"]);
    }

    function openBluetoothTui() {
        Quickshell.execDetached(["kitty", "--class", "floating-tui", "-e", "bluetui"]);
    }

    function openSystemMonitor() {
        Quickshell.execDetached(["kitty", "--class", "floating-btop", "-e", "btop"]);
    }

    function openPowerMenu() {
        Quickshell.execDetached([
            "sh", "-c",
            "if [ -x \"$HOME/.config/rofi/powermenu.sh\" ]; then \"$HOME/.config/rofi/powermenu.sh\"; elif command -v wlogout >/dev/null 2>&1; then wlogout; fi"
        ]);
    }

    function lockScreen() {
        Quickshell.execDetached([
            "sh", "-c",
            "if command -v omarchy-lock >/dev/null 2>&1; then omarchy-lock; else hyprlock; fi"
        ]);
    }

    function copyTailscaleIp() {
        if (root.tailscaleIp !== "") {
            Quickshell.clipboardText = root.tailscaleIp;
            Quickshell.execDetached(["sh", "-c", "command -v notify-send >/dev/null 2>&1 && notify-send -i nix-snowflake 'Tailscale' 'Copied IP: " + root.tailscaleIp + "'"]);
        }
    }

    // =========================================================================
    // 13. TIMERS & STARTUP
    // =========================================================================
    // Second fast sample after initial baseline so CPU % is live immediately on start
    Timer {
        interval: 450
        running: true
        repeat: false
        onTriggered: {
            if (!fastSysPollProc.running) fastSysPollProc.running = true;
        }
    }

    Timer {
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!fastSysPollProc.running) fastSysPollProc.running = true;
            root.refreshIndicatorsNow();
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
        root.refreshIndicatorsNow();
    }
}
