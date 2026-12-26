pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import Quickshell.Bluetooth

Singleton {
    id: root
    readonly property string homeDir: String(Quickshell.env("HOME") || "")

    // 1. Clock & ISO week (0 forks)
    SystemClock { id: sysClock; precision: SystemClock.Seconds }
    property bool clockAltMode: false
    readonly property var enLocale: Qt.locale("en_US")
    readonly property date currentDate: sysClock.date
    function isoWeekNumber(d) {
        const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
        t.setUTCDate(t.getUTCDate() - ((t.getUTCDay() + 6) % 7) + 3);
        const firstThu = t.valueOf(); t.setUTCMonth(0, 1);
        if (t.getUTCDay() !== 4) t.setUTCMonth(0, 1 + ((4 - t.getUTCDay()) + 7) % 7);
        const wk = 1 + Math.ceil((firstThu - t.valueOf()) / 604800000);
        return wk < 10 ? ("0" + wk) : String(wk);
    }
    readonly property string clockDisplayText: root.clockAltMode
        ? (sysClock.date.toLocaleString(root.enLocale, "dd MMMM ") + "W" + root.isoWeekNumber(sysClock.date) + sysClock.date.toLocaleString(root.enLocale, " yyyy"))
        : sysClock.date.toLocaleString(root.enLocale, "dddd HH:mm")
    readonly property string fullDateText: sysClock.date.toLocaleString(root.enLocale, "dddd, d MMMM yyyy") + " · W" + root.isoWeekNumber(sysClock.date)
    function toggleClockFormat() { root.clockAltMode = !root.clockAltMode; }

    // 2. Bar visibility & IPC (0 forks at rest)
    property bool barVisible: true
    FileView { id: barOffFile; path: root.homeDir + "/.local/state/omarchy/toggles/bar-off"; printErrors: false; onLoaded: root.barVisible = false; onLoadFailed: root.barVisible = true }
    function _syncBarOff(vis) { _runBin(vis ? "rm -f \"$HOME/.local/state/omarchy/toggles/bar-off\"" : "mkdir -p \"$HOME/.local/state/omarchy/toggles\" && : > \"$HOME/.local/state/omarchy/toggles/bar-off\""); }
    IpcHandler {
        target: "bar"
        function toggleVisible(): string { root.barVisible = !root.barVisible; root._syncBarOff(root.barVisible); return root.barVisible ? "visible" : "hidden"; }
        function setVisible(mode: string): string {
            const m = String(mode || "").trim().toLowerCase();
            root.barVisible = m === "toggle" ? !root.barVisible : !(m === "false" || m === "0" || m === "hide" || m === "off" || m === "hidden");
            root._syncBarOff(root.barVisible); return root.barVisible ? "visible" : "hidden";
        }
        function status(): string { return JSON.stringify({ visible: root.barVisible }); }
    }

    // 3. OSD overlay state & IPC (0 forks)
    property bool osdVisible: false; property bool osdIsMuted: false; property bool osdHasValue: false
    property string osdIconKey: "info"; property string osdGlyph: "\uf313"; property string osdMessage: ""
    property real osdValue: 0; property real osdMax: 100; property int osdPercent: 0
    readonly property var _osdMap: ({
        "volume-muted": "", "muted": "", "volume-low": "", "volume-medium": "",
        "keyboard": "󰌌", "kbd": "󰌌", "microphone": "󰍬", "mic": "󰍬", "microphone-muted": "󰍭", "mic-muted": "󰍭",
        "power-profile-power-saver": "󰌪", "power-saver": "󰌪", "power-profile-balanced": "󰊚", "balanced": "󰊚",
        "power-profile-performance": "󰓅", "performance": "󰓅", "stay-awake": "", "idle": "", "gaps": "", "zen": ""
    })
    function _osdGlyphFor(iconName, pct) {
        const k = String(iconName || "").trim(), kl = k.toLowerCase();
        if (root._osdMap[kl]) return root._osdMap[kl];
        if (kl === "volume-high" || kl === "volume") return pct !== null && pct <= 0 ? "" : (pct !== null && pct < 34 ? "" : (pct !== null && pct < 67 ? "" : ""));
        if (kl === "brightness" || kl === "display") return pct !== null && pct < 35 ? "󰃞" : (pct !== null && pct < 75 ? "󰃟" : "󰃠");
        return kl.indexOf("nightlight") === 0 ? "󰔎" : (kl.indexOf("dnd") === 0 ? "󰂛" : ((k !== "" && k.codePointAt(0) > 127) ? k : "\uf313"));
    }
    function showOsd(iconKey, message, value, maxVal, durationMs) {
        const hasVal = value !== undefined && value !== null && String(value).trim() !== "" && isFinite(Number(value));
        const mx = (maxVal !== undefined && Number(maxVal) > 0) ? Number(maxVal) : 100;
        const val = hasVal ? Math.max(0, Math.min(mx, Number(value))) : 0, pct = hasVal ? Math.round((val / mx) * 100) : null, kl = String(iconKey || "").trim().toLowerCase();
        root.osdIconKey = String(iconKey || "info"); root.osdHasValue = hasVal; root.osdMax = mx; root.osdValue = val;
        root.osdPercent = pct !== null ? pct : 0; root.osdMessage = String(message || "").trim();
        root.osdIsMuted = kl === "volume-muted" || kl === "muted" || kl === "microphone-muted" || kl === "mic-muted";
        root.osdGlyph = root._osdGlyphFor(iconKey, pct);
        osdHideTimer.interval = (durationMs !== undefined && Number(durationMs) > 0) ? Math.round(Number(durationMs)) : 1200;
        osdHideTimer.restart(); root.osdVisible = true;
    }
    function showOsdPayload(payloadJson) {
        if (!payloadJson || typeof payloadJson !== "string") return "invalid";
        try { const o = JSON.parse(payloadJson); if (!o || typeof o !== "object") return "invalid"; root.showOsd(o.icon, o.message, o.value, o.max, o.duration); }
        catch (e) { root.showOsd("info", payloadJson, null, 100, 1200); }
        return "shown";
    }
    Timer { id: osdHideTimer; interval: 1200; repeat: false; onTriggered: root.osdVisible = false }
    IpcHandler {
        target: "osd"
        function show(payloadJson: string): string { return root.showOsdPayload(payloadJson); }
        function trigger(payloadJson: string): string { return root.showOsdPayload(payloadJson); }
        function close(): string { osdHideTimer.stop(); root.osdVisible = false; return "closed"; }
        function state(): string { return JSON.stringify({ visible: root.osdVisible, icon: root.osdIconKey, glyph: root.osdGlyph, message: root.osdMessage, hasValue: root.osdHasValue, value: root.osdValue, max: root.osdMax, percent: root.osdPercent }); }
    }

    // 4. Compositor workspaces & keyboard layout (streaming mmsg on Mango = 0 forks/min)
    property string compositor: "mango"; property bool mangoConnected: false; property var monitorsState: ({})
    property var fallbackWorkspaces: [1, 2, 3, 4, 5].map(function(i) { return { index: i, name: String(i), is_active: i === 1, is_urgent: false, client_count: i === 1 ? 1 : 0 }; })
    property bool kbMultiLayout: false; property string kbShortCode: "US"; property string kbFullName: "English (US)"
    function _kbCode(name) {
        const s = String(name || "").trim(), l = s.toLowerCase();
        if (!s || l.indexOf("english") !== -1 || l === "us" || l === "en") return "US";
        if (l.indexOf("french") !== -1 || l === "fr" || l.indexOf("azerty") !== -1) return "FR";
        const a = s.replace(/[^A-Za-z]/g, "").slice(0, 2).toUpperCase();
        return a.length === 2 ? a : "US";
    }
    FileView { id: mangoCfgFile; path: root.homeDir + "/.config/mango/config.conf"; printErrors: false; onLoaded: if (root.compositor === "mango") root.kbMultiLayout = /^xkb_rules_layout=.*,.*$/m.test(text()) }
    function visibleWorkspacesForScreen(screenName) {
        const m = root.monitorsState, keys = Object.keys(m);
        const all = (screenName && m[screenName] && m[screenName].tags) ? m[screenName].tags : (keys.length > 0 && m[keys[0]].tags ? m[keys[0]].tags : root.fallbackWorkspaces);
        const out = all.filter(function(t) { return t && (t.index <= 5 || t.is_active || t.is_urgent || Number(t.client_count || 0) > 0); });
        return out.length > 0 ? out : root.fallbackWorkspaces;
    }
    function switchWorkspace(index) {
        if (root.compositor === "mango") Quickshell.execDetached(["mmsg", "dispatch", "view," + String(index) + ",0"]);
        else if (root.compositor === "hyprland") { Quickshell.execDetached(["hyprctl", "dispatch", "workspace", String(index)]); wmPollTimer.restart(); }
        else if (root.compositor === "niri") { Quickshell.execDetached(["niri", "msg", "action", "focus-workspace", String(index)]); wmPollTimer.restart(); }
    }
    function toggleWorkspace(index) { if (root.compositor === "mango") Quickshell.execDetached(["mmsg", "dispatch", "toggleview," + String(index) + ",0"]); else switchWorkspace(index); }
    function stepWorkspace(screenName, step) {
        const shown = root.visibleWorkspacesForScreen(screenName); let idx = 0;
        for (let i = 0; i < shown.length; i++) if (shown[i].is_active) { idx = i; break; }
        const nxt = Math.max(0, Math.min(shown.length - 1, idx + step));
        if (nxt !== idx) root.switchWorkspace(shown[nxt].index);
    }
    function switchKeyboardLayout() {
        if (root.compositor === "mango") Quickshell.execDetached(["mmsg", "dispatch", "switch_keyboard_layout,0"]);
        else if (root.compositor === "hyprland") { Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]); wmPollTimer.restart(); }
        else if (root.compositor === "niri") { Quickshell.execDetached(["niri", "msg", "action", "switch-layout", "next"]); wmPollTimer.restart(); }
    }
    Process {
        id: mangoMonitorsWatcher; command: ["mmsg", "watch", "all-monitors"]; running: root.compositor === "mango"
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    const obj = JSON.parse(line); if (!obj || !Array.isArray(obj.monitors)) return;
                    root.mangoConnected = true; const map = {};
                    obj.monitors.forEach(function(m) {
                        if (!m || !m.name) return;
                        map[m.name] = { tags: (m.tags || []).map(function(t) { return { index: t.index, name: String(t.index), is_active: Boolean(t.is_active), is_urgent: Boolean(t.is_urgent), client_count: Number(t.client_count || 0) }; }) };
                        if (m.keyboardlayout) { root.kbFullName = String(m.keyboardlayout); root.kbShortCode = root._kbCode(m.keyboardlayout); }
                    });
                    root.monitorsState = map;
                } catch (e) {}
            }
        }
        onExited: function(code) { if (!root.mangoConnected && code !== 0) root.compositor = "wayland"; else if (root.compositor === "mango") mangoReconnect.restart(); }
    }
    Timer { id: mangoReconnect; interval: 2000; repeat: false; onTriggered: if (root.compositor === "mango" && !mangoMonitorsWatcher.running) mangoMonitorsWatcher.running = true }
    Process {
        id: wmStatePoll
        command: root.compositor === "hyprland" ? ["sh", "-c", "hyprctl -j workspaces 2>/dev/null; echo '---SEP---'; hyprctl -j activeworkspace 2>/dev/null"] : ["niri", "msg", "-j", "workspaces"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    if (root.compositor === "hyprland") {
                        const p = this.text.split("---SEP---"), ws = JSON.parse(p[0] || "[]"), act = Number((JSON.parse(p[1] || "{}")).id || 1), byId = {}, tags = [];
                        ws.forEach(function(w) { byId[w.id] = w; });
                        for (let id = 1; id <= Math.max(10, act); id++) tags.push({ index: id, name: String(id), is_active: id === act, is_urgent: false, client_count: byId[id] ? Number(byId[id].windows || 0) : 0 });
                        root.monitorsState = ({ "default": { tags: tags } });
                    } else if (root.compositor === "niri") {
                        const ws = JSON.parse(this.text || "[]").sort(function(a, b) { return (a.idx || 0) - (b.idx || 0); }), byMon = {};
                        ws.forEach(function(w, i) { const mn = w.output || "default"; if (!byMon[mn]) byMon[mn] = { tags: [] }; byMon[mn].tags.push({ index: w.idx || (i + 1), name: String(w.idx || (i + 1)), is_active: Boolean(w.is_active || w.is_focused), is_urgent: Boolean(w.is_urgent), client_count: w.active_window_id ? 1 : 0 }); });
                        root.monitorsState = byMon;
                    }
                } catch (e) {}
            }
        }
    }
    Timer { id: wmPollTimer; interval: 1500; running: root.compositor === "hyprland" || root.compositor === "niri"; repeat: true; triggeredOnStart: true; onTriggered: if (!wmStatePoll.running) wmStatePoll.running = true }

    // 5. Active indicators via zero-fork FileView + IPC refresh (0 forks/min)
    property bool screenRecordingActive: false; property bool stayAwakeActive: false; property bool nightlightActive: false; property bool dndActive: false
    FileView { id: recFile; path: root.homeDir + "/.cache/omarchy-recording-file"; printErrors: false; onLoaded: root.screenRecordingActive = text().trim() !== ""; onLoadFailed: root.screenRecordingActive = false }
    FileView { id: awakeFile; path: root.homeDir + "/.local/state/omarchy/indicators/stay-awake"; printErrors: false; onLoaded: root.stayAwakeActive = true; onLoadFailed: root.stayAwakeActive = false }
    FileView { id: nlFile; path: root.homeDir + "/.local/state/omarchy/indicators/nightlight"; printErrors: false; onLoaded: root.nightlightActive = true; onLoadFailed: root.nightlightActive = false }
    FileView { id: dndFile; path: root.homeDir + "/.local/state/omarchy/indicators/dnd"; printErrors: false; onLoaded: root.dndActive = true; onLoadFailed: root.dndActive = false }
    function refreshIndicatorsNow() { recFile.reload(); awakeFile.reload(); nlFile.reload(); dndFile.reload(); barOffFile.reload(); mangoCfgFile.reload(); if (root._blMax > 0) blCurFile.reload(); }
    IpcHandler { target: "indicators"; function refresh(): string { root.refreshIndicatorsNow(); return "refreshed"; } }
    function _runBin(cmd) { Quickshell.execDetached(["sh", "-c", "export PATH=\"$HOME/.local/bin:$PATH\"; " + cmd]); }
    function toggleScreenRecord() { _runBin("omarchy-screenrecord"); }
    function toggleStayAwake() { _runBin("omarchy-toggle-idle"); }
    function toggleNightlight() { _runBin("omarchy-toggle-nightlight"); }
    function toggleDnd() { _runBin("omarchy-toggle-dnd"); }

    // 6. Media / MPRIS via native Quickshell.Services.Mpris (0 forks/min)
    readonly property var activePlayer: {
        const list = Mpris.players.values; if (!list || list.length === 0) return null;
        for (let i = 0; i < list.length; i++) if (list[i] && list[i].playbackState === MprisPlaybackState.Playing) return list[i];
        return list[0];
    }
    readonly property bool mediaPlaying: activePlayer !== null && activePlayer.playbackState === MprisPlaybackState.Playing
    readonly property bool mediaAvailable: activePlayer !== null && (activePlayer.trackTitle !== "" || activePlayer.identity !== "")
    readonly property string mediaTitle: activePlayer ? (activePlayer.trackTitle || activePlayer.identity || "Media") : ""
    readonly property string mediaArtist: activePlayer ? (activePlayer.trackArtist || "") : ""
    readonly property string mediaIdentity: activePlayer ? (activePlayer.identity || "") : ""
    function mediaToggle() { if (activePlayer && activePlayer.canTogglePlaying) activePlayer.togglePlaying(); else Quickshell.execDetached(["playerctl", "play-pause"]); }
    function mediaNext() { if (activePlayer && activePlayer.canGoNext) activePlayer.next(); else Quickshell.execDetached(["playerctl", "next"]); }
    function mediaPrev() { if (activePlayer && activePlayer.canGoPrevious) activePlayer.previous(); else Quickshell.execDetached(["playerctl", "previous"]); }

    // 7. Audio & Mic via native PipeWire PwObjectTracker (0 forks/min)
    PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource].filter(function(x) { return x !== null; }) }
    readonly property bool _pwSinkOk: Pipewire.defaultAudioSink !== null && Pipewire.defaultAudioSink.ready && Pipewire.defaultAudioSink.audio !== null && !isNaN(Pipewire.defaultAudioSink.audio.volume)
    readonly property int volumePercent: _pwSinkOk ? Math.round(Pipewire.defaultAudioSink.audio.volume * 100) : 0
    readonly property bool volumeMuted: _pwSinkOk ? Pipewire.defaultAudioSink.audio.muted : false
    readonly property string audioSinkDescription: (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.description) ? Pipewire.defaultAudioSink.description : "Default Output"
    readonly property bool micMuted: Pipewire.defaultAudioSource !== null && Pipewire.defaultAudioSource.ready && Pipewire.defaultAudioSource.audio !== null ? Pipewire.defaultAudioSource.audio.muted : false
    readonly property bool micRecording: {
        const g = Pipewire.linkGroups ? Pipewire.linkGroups.values : null; if (!g) return false;
        for (let i = 0; i < g.length; i++) if (g[i] && g[i].source && g[i].target && !g[i].source.isSink && !g[i].source.isStream && g[i].target.isStream && !g[i].target.isSink) return true;
        return false;
    }
    function adjustVolume(deltaPercent) {
        const d = (deltaPercent === undefined || deltaPercent === 0) ? 1 : deltaPercent, amt = Math.abs(d), sub = amt === 1 ? (d >= 0 ? "raise" : "lower") : (d >= 0 ? ("+" + amt) : ("-" + amt));
        _runBin("if command -v omarchy-audio-volume >/dev/null 2>&1; then omarchy-audio-volume " + sub + "; else wpctl set-volume " + (d >= 0 ? "-l 1.0 " : "") + "@DEFAULT_AUDIO_SINK@ " + amt + "%" + (d >= 0 ? "+" : "-") + "; fi");
    }
    function toggleMute() { _runBin("if command -v omarchy-audio-volume >/dev/null 2>&1; then omarchy-audio-volume mute-toggle; else wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle; fi"); }
    function toggleMicMute() { _runBin("if command -v omarchy-audio-volume >/dev/null 2>&1; then omarchy-audio-volume mic-mute; else wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle; fi"); }
    function openAudioMixer() { Quickshell.execDetached(["pavucontrol"]); }

    // 8. Backlight via zero-fork sysfs FileView (0 forks/min)
    readonly property var _blDirs: ["intel_backlight", "amdgpu_bl0", "amdgpu_bl1", "nvidia_0", "nvidia_wmi_ec_backlight", "acpi_video0"]
    property int _blIdx: 0; property int _blMax: 0; readonly property bool brightnessAvailable: _blMax > 0; property int brightnessPercent: 100
    FileView { id: blMaxFile; path: root._blIdx < root._blDirs.length ? ("/sys/class/backlight/" + root._blDirs[root._blIdx] + "/max_brightness") : ""; printErrors: false; onLoaded: { root._blMax = parseInt(text().trim(), 10) || 0; if (root._blMax > 0) blCurFile.reload(); } onLoadFailed: if (root._blIdx + 1 < root._blDirs.length) root._blIdx += 1 }
    FileView { id: blCurFile; path: root._blMax > 0 ? ("/sys/class/backlight/" + root._blDirs[root._blIdx] + "/brightness") : ""; printErrors: false; onLoaded: if (root._blMax > 0) root.brightnessPercent = Math.round(((parseInt(text().trim(), 10) || 0) / root._blMax) * 100) }
    function adjustBrightness(deltaPercent) {
        if (!root.brightnessAvailable) return;
        const amt = Math.abs(deltaPercent), arg = deltaPercent >= 0 ? ("+" + amt + "%") : (amt + "%-");
        _runBin("if command -v omarchy-brightness >/dev/null 2>&1; then omarchy-brightness " + arg + "; else brightnessctl --class=backlight set " + arg + "; fi");
        blDelay.restart();
    }
    Timer { id: blDelay; interval: 90; repeat: false; onTriggered: blCurFile.reload() }

    // 9. Battery via native UPower + CPU/RAM/LoadAvg via zero-fork /proc FileViews (0 forks/min)
    readonly property var _bat: UPower.displayDevice
    readonly property bool batteryAvailable: _bat !== null && _bat.ready && _bat.isLaptopBattery
    readonly property int batteryPercent: batteryAvailable ? Math.max(0, Math.min(100, Math.round(_bat.percentage * 100))) : 100
    readonly property bool batteryCharging: batteryAvailable && (_bat.state === UPowerDeviceState.Charging || _bat.state === UPowerDeviceState.PendingCharge)
    readonly property bool batteryPlugged: batteryAvailable && (!UPower.onBattery || batteryCharging || _bat.state === UPowerDeviceState.FullyCharged)
    readonly property string batteryStatus: !batteryAvailable ? "Full" : (_bat.state === UPowerDeviceState.Charging ? "Charging" : (_bat.state === UPowerDeviceState.Discharging ? "Discharging" : (_bat.state === UPowerDeviceState.FullyCharged ? "Full" : UPowerDeviceState.toString(_bat.state))))
    readonly property string batteryWatts: (batteryAvailable && _bat.changeRate > 0.1) ? _bat.changeRate.toFixed(1) + "W" : ""

    property int cpuPercent: 0; property int cpuCores: 1; property string cpuLoadAvg: "0.00 · 0.00 · 0.00"
    property int ramPercent: 0; property string ramUsedGiB: "0.0"; property string ramTotalGiB: "0.0"
    property double _prevIdle: 0; property double _prevTotal: 0
    FileView {
        id: statFile; path: "/proc/stat"; printErrors: false
        onLoaded: {
            const lines = text().split("\n"); let cores = 0;
            for (let i = 0; i < lines.length; i++) {
                const ln = lines[i];
                if (ln.indexOf("cpu ") === 0) {
                    const p = ln.trim().split(/\s+/); let tot = 0;
                    for (let j = 1; j < p.length; j++) tot += parseFloat(p[j]) || 0;
                    const idl = (parseFloat(p[4]) || 0) + (parseFloat(p[5]) || 0);
                    if (root._prevTotal > 0 && tot > root._prevTotal) root.cpuPercent = Math.max(0, Math.min(100, Math.round(((tot - root._prevTotal - (idl - root._prevIdle)) / (tot - root._prevTotal)) * 100)));
                    root._prevTotal = tot; root._prevIdle = idl;
                } else if (/^cpu[0-9]+\s/.test(ln)) cores++; else if (cores > 0) break;
            }
            if (cores > 0) root.cpuCores = cores;
        }
    }
    FileView { id: memFile; path: "/proc/meminfo"; printErrors: false; onLoaded: { const mTot = text().match(/^MemTotal:\s+(\d+)/m), mAv = text().match(/^MemAvailable:\s+(\d+)/m), tot = mTot ? parseFloat(mTot[1]) : 0, av = mAv ? parseFloat(mAv[1]) : 0; if (tot > 0) { const u = Math.max(0, tot - av); root.ramPercent = Math.round((u / tot) * 100); root.ramUsedGiB = (u / 1048576).toFixed(1); root.ramTotalGiB = (tot / 1048576).toFixed(1); } } }
    FileView { id: loadFile; path: "/proc/loadavg"; printErrors: false; onLoaded: { const p = text().trim().split(/\s+/); if (p.length >= 3) root.cpuLoadAvg = p[0] + " · " + p[1] + " · " + p[2]; } }

    // 10. Network (/proc FileViews + 30s direct nmcli/tailscale = 4 forks/min) & Bluetooth (native DBus)
    property bool netConnected: false; property string netType: "none"; property string netSsid: ""
    property int netSignal: 0; property string netDevice: ""; property string netIp: ""; property string _lastRouteSig: ""
    property bool tailscaleRunning: false; property string tailscaleIp: ""; property string tailscaleHost: ""; property int tailscalePeersOnline: 0
    FileView { id: wirelessFile; path: "/proc/net/wireless"; printErrors: false; onLoaded: { const l = text().trim().split("\n"); if (l.length >= 3) { const c = l[2].trim().split(/\s+/); if (c.length >= 3) root.netSignal = Math.min(100, Math.max(0, Math.round(parseFloat(c[2]) * 100 / 70))); } } }
    FileView { id: routeFile; path: "/proc/net/route"; printErrors: false; onLoaded: { const s = text().trim(); if (root._lastRouteSig !== "" && s !== root._lastRouteSig && !nmProc.running) nmProc.running = true; root._lastRouteSig = s; } }
    Process {
        id: nmProc; command: ["nmcli", "-t", "-f", "GENERAL.TYPE,GENERAL.STATE,GENERAL.CONNECTION,GENERAL.DEVICE,IP4.ADDRESS", "device", "show"]
        stdout: StdioCollector { waitForEnd: true; onStreamFinished: {
            let fType = "none", fName = "", fDev = "", fIp = "";
            this.text.trim().split(/\n\s*\n/).forEach(function(b) {
                const t = (b.match(/^GENERAL\.TYPE:(.*)$/m) || [])[1] || "", st = (b.match(/^GENERAL\.STATE:(.*)$/m) || [])[1] || "";
                if ((t === "ethernet" || t === "wifi") && st.indexOf("100") === 0 && (t === "ethernet" || fType === "none")) {
                    fType = t; fName = ((b.match(/^GENERAL\.CONNECTION:(.*)$/m) || [])[1] || (t === "ethernet" ? "Wired" : "Wi-Fi")).trim();
                    fDev = ((b.match(/^GENERAL\.DEVICE:(.*)$/m) || [])[1] || "").trim(); fIp = (((b.match(/^IP4\.ADDRESS\[1\]:(.*)$/m) || [])[1] || "").split("/")[0] || "").trim();
                }
            });
            root.netConnected = fType !== "none"; root.netType = fType; root.netSsid = fName; root.netDevice = fDev; root.netIp = fIp;
            if (fType !== "wifi") root.netSignal = 0;
        } }
    }
    Process {
        id: tsProc; command: ["tailscale", "status", "--json"]
        stdout: StdioCollector { waitForEnd: true; onStreamFinished: {
            const raw = this.text.trim(); if (!raw || raw[0] !== "{") { root.tailscaleRunning = false; return; }
            try {
                const ts = JSON.parse(raw); root.tailscaleRunning = ts.BackendState === "Running";
                root.tailscaleIp = (ts.TailscaleIPs && ts.TailscaleIPs.length > 0) ? String(ts.TailscaleIPs[0]) : "";
                root.tailscaleHost = (ts.Self && ts.Self.HostName) ? String(ts.Self.HostName) : "";
                let n = 0; if (ts.Peer) Object.keys(ts.Peer).forEach(function(k) { if (ts.Peer[k] && ts.Peer[k].Online) n++; });
                root.tailscalePeersOnline = n;
            } catch (e) { root.tailscaleRunning = false; }
        } }
    }

    readonly property bool btAvailable: Bluetooth.defaultAdapter !== null
    readonly property bool btEnabled: btAvailable && Bluetooth.defaultAdapter.enabled
    readonly property string btAdapterName: btAvailable ? Bluetooth.defaultAdapter.name : "Bluetooth"
    readonly property var btConnectedDevices: Bluetooth.devices.values ? Bluetooth.devices.values.filter(function(d) { return d && d.connected; }) : []
    readonly property int btConnectedCount: btConnectedDevices.length
    readonly property string btConnectedSummary: btConnectedDevices.map(function(d) { return (d.name || d.deviceName || d.address) + (d.batteryAvailable && d.battery >= 0 ? (" (" + (d.battery <= 1.0 ? Math.round(d.battery * 100) : Math.round(d.battery)) + "%)") : ""); }).join("\n")

    // 11. Actions, timers & startup
    function refreshNetNow() { if (!nmProc.running) nmProc.running = true; if (!tsProc.running) tsProc.running = true; }
    function openControlMenu() { _runBin("if pgrep -x rofi >/dev/null 2>&1; then pkill -x rofi; elif command -v omarchy-menu >/dev/null 2>&1; then omarchy-menu; else rofi -show drun; fi"); }
    function openThemeMenu() { _runBin("if command -v omarchy-theme >/dev/null 2>&1; then omarchy-theme menu; fi"); }
    function openWallpaperMenu() { _runBin("if command -v omarchy-wallpaper >/dev/null 2>&1; then omarchy-wallpaper menu; fi"); }
    function openNetworkTui() { Quickshell.execDetached(["kitty", "--class", "floating-tui", "-e", "impala"]); netPostTuiTimer.restart(); }
    function openBluetoothTui() { Quickshell.execDetached(["kitty", "--class", "floating-tui", "-e", "bluetui"]); }
    function openSystemMonitor() { Quickshell.execDetached(["kitty", "--class", "floating-btop", "-e", "btop"]); }
    function openPowerMenu() { _runBin("if [ -x \"$HOME/.config/rofi/powermenu.sh\" ]; then \"$HOME/.config/rofi/powermenu.sh\"; elif command -v wlogout >/dev/null 2>&1; then wlogout; fi"); }
    function lockScreen() { _runBin("if command -v omarchy-lock >/dev/null 2>&1; then omarchy-lock; else hyprlock; fi"); }
    function copyTailscaleIp() { if (root.tailscaleIp !== "") { Quickshell.clipboardText = root.tailscaleIp; _runBin("command -v notify-send >/dev/null 2>&1 && notify-send -i nix-snowflake 'Tailscale' 'Copied IP: " + root.tailscaleIp + "'"); } }

    Timer { interval: 450; running: true; repeat: false; onTriggered: statFile.reload() }
    Timer { interval: 2000; running: true; repeat: true; triggeredOnStart: true; onTriggered: { statFile.reload(); memFile.reload(); loadFile.reload(); wirelessFile.reload(); routeFile.reload(); } }
    Timer { interval: 30000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.refreshNetNow() }
    Timer { id: netPostTuiTimer; interval: 2500; repeat: false; onTriggered: root.refreshNetNow() }
    Component.onCompleted: {
        root.compositor = String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== "" ? "hyprland" : (String(Quickshell.env("NIRI_SOCKET") || "") !== "" ? "niri" : "mango");
        blMaxFile.reload(); root.refreshIndicatorsNow();
    }
}
