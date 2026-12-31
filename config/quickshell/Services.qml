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
    readonly property string userName: String(Quickshell.env("USER") || "mwx")
    readonly property string _safePathCmd: "export PATH=\"/etc/profiles/per-user/${USER:-$(id -un)}/bin:/run/current-system/sw/bin:$PATH:$HOME/.local/bin\"; "

    // 1. Clock & ISO week (0 forks)
    SystemClock { id: sysClock; precision: SystemClock.Seconds }
    property bool clockAltMode: false
    readonly property var enLocale: Qt.locale("en_US")
    readonly property date currentDate: sysClock.date
    function isoWeekNumber(d) {
        const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
        t.setUTCDate(t.getUTCDate() - ((t.getUTCDay() + 6) % 7) + 3);
        const firstThu = t.valueOf();
        t.setUTCMonth(0, 1);
        if (t.getUTCDay() !== 4) t.setUTCMonth(0, 1 + ((4 - t.getUTCDay()) + 7) % 7);
        const wk = 1 + Math.ceil((firstThu - t.valueOf()) / 604800000);
        return wk < 10 ? ("0" + wk) : String(wk);
    }
    readonly property string islandTimeText: sysClock.date.toLocaleString(root.enLocale, "HH:mm")
    readonly property string islandDateShortText: sysClock.date.toLocaleString(root.enLocale, "ddd, MMM d")

    // 2. Unified Dynamic Island Modes ("resting" | "sound" | "walls" | "theme" | "network" | "wifi" | "bt" | "hub") & Spotlight state
    property bool islandVisible: true
    property string islandMode: "resting"
    readonly property bool islandExpanded: root.islandMode !== "resting"
    property string islandTab: "hub"
    property bool spotlightVisible: false

    function normalizeIslandMode(rawMode) {
        const m = String(rawMode || "").trim().toLowerCase();
        if (m === "" || m === "hub" || m === "control" || m === "island") return "hub";
        if (m === "resting" || m === "close" || m === "closed" || m === "collapse" || m === "collapsed" || m === "none") return "resting";
        if (m === "sound" || m === "media" || m === "music" || m === "audio" || m === "volume") return "sound";
        if (m === "walls" || m === "wall" || m === "wallpaper" || m === "wallpapers") return "walls";
        if (m === "theme" || m === "themes" || m === "icons" || m === "appearance") return "theme";
        if (m === "network" || m === "net") return "network";
        if (m === "wifi" || m === "wlan") return "wifi";
        if (m === "bt" || m === "bluetooth") return "bt";
        return "hub";
    }

    function openIsland(modeName) {
        const m = root.normalizeIslandMode(modeName);
        if (m === "resting") {
            return root.closeIsland();
        }
        root.spotlightVisible = false;
        root.islandMode = m;
        if (m === "walls") root.islandTab = "walls";
        else if (m === "theme") root.islandTab = "theme";
        else if (m === "wifi" || m === "network") root.islandTab = "wifi";
        else if (m === "bt") root.islandTab = "bt";
        else root.islandTab = "hub";
        root.refreshIslandData(false);
        if (m === "bt" || m === "hub") {
            root.refreshBluetoothDevices();
        }
        return m;
    }

    function closeIsland() {
        root.islandMode = "resting";
        return "resting";
    }

    function toggleIslandMode(modeName) {
        const m = root.normalizeIslandMode(modeName);
        if (m === "resting") {
            return root.closeIsland();
        }
        if (root.islandMode === m) {
            return root.closeIsland();
        }
        return root.openIsland(m);
    }

    function toggleIsland() {
        return root.toggleIslandMode("hub");
    }

    function islandStateJson() {
        return JSON.stringify({
            mode: root.islandMode,
            expanded: root.islandExpanded,
            tab: root.islandTab,
            visible: root.islandVisible,
            activeWallpaper: root.currentWallpaper,
            selectedWallpaper: root.selectedWallpaper,
            wallpaperApplyCount: root.wallpaperApplyCount,
            activeThemeSlug: root.activeThemeSlug,
            selectedThemeSlug: root.selectedThemeSlug,
            themeApplyCount: root.themeApplyCount,
            cavaActive: root.cavaActive,
            cavaLevels: root.cavaLevels,
            btEnabled: root.btEnabled,
            btScanning: root.btScanning,
            btKeyMissingMac: root.btKeyMissingMac,
            btStatusMessage: root.btStatusMessage,
            btDeviceCount: root.btDevices.length,
            wifiEnabled: root.wifiEnabled,
            wifiScanning: root.wifiScanning,
            netConnected: root.netConnected,
            netSsid: root.netSsid,
            netSignal: root.netSignal,
            wifiStatusMessage: root.wifiStatusMessage,
            wifiPasswordSsid: root.wifiPasswordSsid,
            wifiNetworkCount: root.wifiNetworks.length
        });
    }

    function openSpotlight() {
        root.islandMode = "resting";
        root.spotlightVisible = true;
        root.refreshIconIndexIfNeeded();
        return "visible";
    }
    function closeSpotlight() {
        root.spotlightVisible = false;
        return "hidden";
    }
    function toggleSpotlight() {
        if (root.spotlightVisible) {
            return root.closeSpotlight();
        }
        return root.openSpotlight();
    }
    function spotlightStateJson() {
        return JSON.stringify({ visible: root.spotlightVisible });
    }

    IpcHandler {
        target: "bar"
        function toggleVisible(): string {
            root.islandVisible = !root.islandVisible;
            return root.islandVisible ? "visible" : "hidden";
        }
        function setVisible(mode: string): string {
            const m = String(mode || "").trim().toLowerCase();
            const vis = m === "toggle" ? !root.islandVisible : !(m === "false" || m === "0" || m === "hide" || m === "off" || m === "hidden");
            root.islandVisible = vis;
            return vis ? "visible" : "hidden";
        }
        function status(): string {
            return JSON.stringify({ visible: root.islandVisible, mode: root.islandMode });
        }
    }

    // 2B. Live PipeWire Mini-Cava Visualizer Engine (6 symmetrical bars, 0% CPU sleep when silent)
    property var cavaLevels: [0, 0, 0, 0, 0, 0]
    property bool cavaActive: false
    property bool _cavaIsZero: true

    Timer {
        id: cavaSilenceTimer
        interval: 1000
        repeat: false
        onTriggered: {
            root.cavaActive = false;
            if (!root._cavaIsZero) {
                root.cavaLevels = [0, 0, 0, 0, 0, 0];
                root._cavaIsZero = true;
            }
        }
    }

    function processCavaLine(line) {
        const s = String(line || "").trim();
        if (!s) return JSON.stringify({ active: root.cavaActive, levels: root.cavaLevels });
        const parts = s.split(";");
        const lvls = [0, 0, 0, 0, 0, 0];
        let maxRaw = 0;
        let count = 0;
        for (let i = 0; i < parts.length && count < 6; i++) {
            const tok = parts[i].trim();
            if (tok === "") continue;
            const raw = Math.max(0, Math.min(100, parseInt(tok, 10) || 0));
            if (raw > maxRaw) maxRaw = raw;
            lvls[count] = raw / 100.0;
            count++;
        }
        if (count === 0) return JSON.stringify({ active: root.cavaActive, levels: root.cavaLevels });

        if (maxRaw >= 3) {
            if (cavaSilenceTimer.running) cavaSilenceTimer.stop();
            if (!root.cavaActive) root.cavaActive = true;
        } else if (maxRaw <= 1) {
            if (root.cavaActive && !cavaSilenceTimer.running) {
                cavaSilenceTimer.restart();
            }
        } else if (root.cavaActive && cavaSilenceTimer.running) {
            cavaSilenceTimer.stop();
        }

        if (maxRaw === 0) {
            if (!root._cavaIsZero) {
                root.cavaLevels = [0, 0, 0, 0, 0, 0];
                root._cavaIsZero = true;
            }
        } else {
            root.cavaLevels = lvls;
            root._cavaIsZero = false;
        }
        return JSON.stringify({ active: root.cavaActive, levels: root.cavaLevels });
    }

    Process {
        id: cavaProc
        command: [
            "sh", "-c",
            root._safePathCmd +
            "command -v cava >/dev/null 2>&1 || exit 127; " +
            "cfg=\"/tmp/maxy-cava-$(id -u).conf\"; " +
            "printf '[general]\\nframerate = 60\\nbars = 6\\nautosens = 1\\nsleep_timer = 2\\n\\n[input]\\nmethod = pipewire\\nsource = auto\\n\\n[output]\\nmethod = raw\\nraw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 100\\nbar_delimiter = 59\\nframe_delimiter = 10\\n\\n[smoothing]\\nmonstercat = 1\\nnoise_reduction = 75\\n' > \"$cfg\"; " +
            "exec cava -p \"$cfg\""
        ]
        running: true
        stdout: SplitParser {
            onRead: function(line) {
                root.processCavaLine(line);
            }
        }
        onExited: function(code) {
            cavaSilenceTimer.stop();
            root.cavaActive = false;
            if (!root._cavaIsZero) {
                root.cavaLevels = [0, 0, 0, 0, 0, 0];
                root._cavaIsZero = true;
            }
            cavaRestartTimer.interval = (code === 127) ? 10000 : 3500;
            cavaRestartTimer.restart();
        }
    }

    Timer {
        id: cavaRestartTimer
        interval: 3500
        repeat: false
        onTriggered: if (!cavaProc.running) cavaProc.running = true
    }

    // 3. OSD overlay state & IPC (bottom-of-screen sound & luminosity teller)
    property bool osdVisible: false
    property bool osdIsMuted: false
    property bool osdHasValue: false
    property string osdIconKey: "info"
    property string osdGlyph: "\uf313"
    property string osdMessage: ""
    property real osdValue: 0
    property real osdMax: 100
    property int osdPercent: 0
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
        const val = hasVal ? Math.max(0, Math.min(mx, Number(value))) : 0;
        const pct = hasVal ? Math.round((val / mx) * 100) : null;
        const kl = String(iconKey || "").trim().toLowerCase();
        root.osdIconKey = String(iconKey || "info");
        root.osdHasValue = hasVal;
        root.osdMax = mx;
        root.osdValue = val;
        root.osdPercent = pct !== null ? pct : 0;
        root.osdMessage = String(message || "").trim();
        root.osdIsMuted = kl === "volume-muted" || kl === "muted" || kl === "microphone-muted" || kl === "mic-muted";
        root.osdGlyph = root._osdGlyphFor(iconKey, pct);
        osdHideTimer.interval = (durationMs !== undefined && Number(durationMs) > 0) ? Math.round(Number(durationMs)) : 1200;
        osdHideTimer.restart();
        root.osdVisible = true;
    }
    function showOsdPayload(payloadJson) {
        if (!payloadJson || typeof payloadJson !== "string") return "invalid";
        try {
            const o = JSON.parse(payloadJson);
            if (!o || typeof o !== "object") return "invalid";
            root.showOsd(o.icon, o.message, o.value, o.max, o.duration);
        } catch (e) {
            root.showOsd("info", payloadJson, null, 100, 1200);
        }
        return "shown";
    }
    Timer { id: osdHideTimer; interval: 1200; repeat: false; onTriggered: root.osdVisible = false }
    IpcHandler {
        target: "osd"
        function show(payloadJson: string): string { return root.showOsdPayload(payloadJson); }
        function trigger(payloadJson: string): string { return root.showOsdPayload(payloadJson); }
        function close(): string { osdHideTimer.stop(); root.osdVisible = false; return "closed"; }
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

    // 4. Active indicators via zero-fork FileView + IPC refresh
    property bool screenRecordingActive: false
    property bool stayAwakeActive: false
    property bool nightlightActive: false
    property bool dndActive: false
    FileView { id: recFile; path: root.homeDir + "/.cache/omarchy-recording-file"; printErrors: false; onLoaded: root.screenRecordingActive = text().trim() !== ""; onLoadFailed: root.screenRecordingActive = false }
    FileView { id: awakeFile; path: root.homeDir + "/.local/state/omarchy/indicators/stay-awake"; printErrors: false; onLoaded: root.stayAwakeActive = true; onLoadFailed: root.stayAwakeActive = false }
    FileView { id: nlFile; path: root.homeDir + "/.local/state/omarchy/indicators/nightlight"; printErrors: false; onLoaded: root.nightlightActive = true; onLoadFailed: root.nightlightActive = false }
    FileView { id: dndFile; path: root.homeDir + "/.local/state/omarchy/indicators/dnd"; printErrors: false; onLoaded: root.dndActive = true; onLoadFailed: root.dndActive = false }
    function refreshIndicatorsNow() {
        recFile.reload(); awakeFile.reload(); nlFile.reload(); dndFile.reload();
        iconVariantFile.reload();
        if (root._blMax > 0) blCurFile.reload();
        if (!cavaProc.running) cavaProc.running = true;
    }
    IpcHandler { target: "indicators"; function refresh(): string { root.refreshIndicatorsNow(); return "refreshed"; } }
    function _runBin(cmd) { Quickshell.execDetached(["sh", "-c", root._safePathCmd + cmd]); }
    function toggleScreenRecord() { _runBin("omarchy-screenrecord"); }
    function toggleStayAwake() { _runBin("omarchy-toggle-idle"); }
    function toggleNightlight() { _runBin("omarchy-toggle-nightlight"); }
    function toggleDnd() { _runBin("omarchy-toggle-dnd"); }

    // 6. Media / MPRIS via native Quickshell.Services.Mpris + playerctl fallback
    property string _pctlStatus: ""
    property string _pctlTitle: ""
    property string _pctlArtist: ""
    property string _pctlArtUrl: ""
    property string _pctlPlayer: ""

    readonly property var activePlayer: {
        const list = Mpris.players.values;
        if (!list || list.length === 0) return null;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].playbackState === MprisPlaybackState.Playing) return list[i];
        }
        return list[0];
    }
    readonly property bool mediaPlaying: activePlayer !== null
        ? (activePlayer.playbackState === MprisPlaybackState.Playing)
        : (root._pctlStatus === "Playing")
    readonly property bool mediaAvailable: activePlayer !== null
        ? (activePlayer.trackTitle !== "" || activePlayer.identity !== "")
        : (root._pctlTitle !== "" || root._pctlPlayer !== "")
    readonly property string mediaTitle: activePlayer
        ? (activePlayer.trackTitle || activePlayer.identity || "Media")
        : (root._pctlTitle || "No Media Playing")
    readonly property string mediaArtist: activePlayer
        ? (activePlayer.trackArtist || "")
        : root._pctlArtist
    readonly property string mediaIdentity: activePlayer
        ? (activePlayer.identity || "")
        : root._pctlPlayer
    readonly property string mediaArtUrl: activePlayer && activePlayer.trackArtUrl
        ? String(activePlayer.trackArtUrl)
        : root._pctlArtUrl
    readonly property string mediaStatusLabel: mediaPlaying ? "Playing" : (mediaAvailable ? "Paused" : "Idle")

    Process {
        id: pctlFallbackProc
        command: ["playerctl", "metadata", "--format", "{{status}}\t{{title}}\t{{artist}}\t{{mpris:artUrl}}\t{{playerName}}"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const line = this.text.trim();
                if (!line) {
                    root._pctlStatus = ""; root._pctlTitle = ""; root._pctlArtist = ""; root._pctlArtUrl = ""; root._pctlPlayer = "";
                    return;
                }
                const parts = line.split("\t");
                root._pctlStatus = parts[0] || "";
                root._pctlTitle = parts[1] || "";
                root._pctlArtist = parts[2] || "";
                root._pctlArtUrl = parts[3] || "";
                root._pctlPlayer = parts[4] || "";
            }
        }
    }
    function refreshPlayerctlFallback() {
        if (!root.activePlayer && !pctlFallbackProc.running) pctlFallbackProc.running = true;
    }
    function mediaToggle() {
        if (activePlayer && activePlayer.canTogglePlaying) activePlayer.togglePlaying();
        else { Quickshell.execDetached(["playerctl", "play-pause"]); mediaRefreshTimer.restart(); }
    }
    function mediaNext() {
        if (activePlayer && activePlayer.canGoNext) activePlayer.next();
        else { Quickshell.execDetached(["playerctl", "next"]); mediaRefreshTimer.restart(); }
    }
    function mediaPrev() {
        if (activePlayer && activePlayer.canGoPrevious) activePlayer.previous();
        else { Quickshell.execDetached(["playerctl", "previous"]); mediaRefreshTimer.restart(); }
    }
    Timer { id: mediaRefreshTimer; interval: 220; repeat: false; onTriggered: root.refreshPlayerctlFallback() }

    // 7. Audio & Mic via native PipeWire PwObjectTracker
    PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource].filter(function(x) { return x !== null; }) }
    readonly property bool _pwSinkOk: Pipewire.defaultAudioSink !== null && Pipewire.defaultAudioSink.ready && Pipewire.defaultAudioSink.audio !== null && !isNaN(Pipewire.defaultAudioSink.audio.volume)
    readonly property int volumePercent: _pwSinkOk ? Math.round(Pipewire.defaultAudioSink.audio.volume * 100) : root._fallbackVolPct
    readonly property bool volumeMuted: _pwSinkOk ? Pipewire.defaultAudioSink.audio.muted : false
    readonly property string audioSinkDescription: (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.description) ? Pipewire.defaultAudioSink.description : "Default Output"
    readonly property bool micMuted: Pipewire.defaultAudioSource !== null && Pipewire.defaultAudioSource.ready && Pipewire.defaultAudioSource.audio !== null ? Pipewire.defaultAudioSource.audio.muted : false
    readonly property bool micRecording: {
        const g = Pipewire.linkGroups ? Pipewire.linkGroups.values : null;
        if (!g) return false;
        for (let i = 0; i < g.length; i++) {
            if (g[i] && g[i].source && g[i].target && !g[i].source.isSink && !g[i].source.isStream && g[i].target.isStream && !g[i].target.isSink) return true;
        }
        return false;
    }
    property int _fallbackVolPct: 60
    property int _pendingVolPct: -1
    Timer {
        id: volSetTimer
        interval: 55
        repeat: false
        onTriggered: {
            if (root._pendingVolPct < 0) return;
            const p = root._pendingVolPct;
            root._pendingVolPct = -1;
            root._runBin("wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 >/dev/null 2>&1 || true; wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ " + p + "% >/dev/null 2>&1 || true");
        }
    }
    function setVolume(percent) {
        const p = Math.max(0, Math.min(100, Math.round(Number(percent) || 0)));
        root._fallbackVolPct = p;
        if (root._pwSinkOk) {
            if (p > 0 && Pipewire.defaultAudioSink.audio.muted) {
                Pipewire.defaultAudioSink.audio.muted = false;
            }
            Pipewire.defaultAudioSink.audio.volume = p / 100.0;
        } else {
            root._pendingVolPct = p;
            if (!volSetTimer.running) volSetTimer.restart();
        }
    }
    function adjustVolume(deltaPercent) {
        const d = (deltaPercent === undefined || deltaPercent === 0) ? 1 : deltaPercent;
        if (root._pwSinkOk) {
            const nxt = Math.max(0, Math.min(100, root.volumePercent + Math.round(d)));
            root.setVolume(nxt);
            return;
        }
        const amt = Math.abs(d), sub = amt === 1 ? (d >= 0 ? "raise" : "lower") : (d >= 0 ? ("+" + amt) : ("-" + amt));
        _runBin("if command -v omarchy-audio-volume >/dev/null 2>&1; then omarchy-audio-volume " + sub + "; else wpctl set-volume " + (d >= 0 ? "-l 1.0 " : "") + "@DEFAULT_AUDIO_SINK@ " + amt + "%" + (d >= 0 ? "+" : "-") + "; fi");
    }
    function toggleMute() {
        if (root._pwSinkOk) {
            Pipewire.defaultAudioSink.audio.muted = !Pipewire.defaultAudioSink.audio.muted;
        } else {
            _runBin("if command -v omarchy-audio-volume >/dev/null 2>&1; then omarchy-audio-volume mute-toggle; else wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle; fi");
        }
    }
    function switchAudioSink() {
        _runBin("if command -v omarchy-audio-switch >/dev/null 2>&1; then omarchy-audio-switch; fi");
    }
    function toggleMicMute() { _runBin("if command -v omarchy-audio-volume >/dev/null 2>&1; then omarchy-audio-volume mic-mute; else wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle; fi"); }
    function openAudioMixer() { Quickshell.execDetached(["pavucontrol"]); }

    // 8. Backlight via zero-fork sysfs FileView
    readonly property var _blDirs: ["intel_backlight", "amdgpu_bl0", "amdgpu_bl1", "nvidia_0", "nvidia_wmi_ec_backlight", "acpi_video0"]
    property int _blIdx: 0
    property int _blMax: 0
    readonly property bool brightnessAvailable: _blMax > 0
    property int brightnessPercent: 100
    property int _pendingBrightnessPct: -1
    FileView {
        id: blMaxFile
        path: root._blIdx < root._blDirs.length ? ("/sys/class/backlight/" + root._blDirs[root._blIdx] + "/max_brightness") : ""
        printErrors: false
        onLoaded: { root._blMax = parseInt(text().trim(), 10) || 0; if (root._blMax > 0) blCurFile.reload(); }
        onLoadFailed: if (root._blIdx + 1 < root._blDirs.length) root._blIdx += 1
    }
    FileView {
        id: blCurFile
        path: root._blMax > 0 ? ("/sys/class/backlight/" + root._blDirs[root._blIdx] + "/brightness") : ""
        printErrors: false
        onLoaded: if (root._blMax > 0 && root._pendingBrightnessPct < 0) root.brightnessPercent = Math.round(((parseInt(text().trim(), 10) || 0) / root._blMax) * 100)
    }
    Timer {
        id: blSetTimer
        interval: 55
        repeat: false
        onTriggered: {
            if (root._pendingBrightnessPct < 0) return;
            const p = root._pendingBrightnessPct;
            root._pendingBrightnessPct = -1;
            root._runBin("brightnessctl --class=backlight set " + p + "% >/dev/null 2>&1 || true");
            blDelay.restart();
        }
    }
    function setBrightness(percent) {
        const p = Math.max(1, Math.min(100, Math.round(Number(percent) || 1)));
        root.brightnessPercent = p;
        if (!root.brightnessAvailable) return;
        root._pendingBrightnessPct = p;
        if (!blSetTimer.running) blSetTimer.restart();
    }
    function adjustBrightness(deltaPercent) {
        if (!root.brightnessAvailable) return;
        const amt = Math.abs(deltaPercent), arg = deltaPercent >= 0 ? ("+" + amt + "%") : (amt + "%-");
        _runBin("if command -v omarchy-brightness >/dev/null 2>&1; then omarchy-brightness " + arg + "; else brightnessctl --class=backlight set " + arg + "; fi");
        blDelay.restart();
    }
    Timer { id: blDelay; interval: 90; repeat: false; onTriggered: blCurFile.reload() }

    // 9. Battery via native UPower
    readonly property var _bat: UPower.displayDevice
    readonly property bool batteryAvailable: _bat !== null && _bat.ready && _bat.isLaptopBattery
    readonly property int batteryPercent: batteryAvailable ? Math.max(0, Math.min(100, Math.round(_bat.percentage * 100))) : 100
    readonly property bool batteryCharging: batteryAvailable && (_bat.state === UPowerDeviceState.Charging || _bat.state === UPowerDeviceState.PendingCharge)
    readonly property bool batteryPlugged: batteryAvailable && (!UPower.onBattery || batteryCharging || _bat.state === UPowerDeviceState.FullyCharged)
    readonly property string batteryStatus: !batteryAvailable ? "Full" : (_bat.state === UPowerDeviceState.Charging ? "Charging" : (_bat.state === UPowerDeviceState.Discharging ? "Discharging" : (_bat.state === UPowerDeviceState.FullyCharged ? "Full" : UPowerDeviceState.toString(_bat.state))))
    readonly property string batteryWatts: (batteryAvailable && _bat.changeRate > 0.1) ? _bat.changeRate.toFixed(1) + "W" : ""

    // 10. Wi-Fi & Network
    property bool wifiEnabled: true
    property bool netConnected: false
    property string netType: "none"
    property string netSsid: ""
    property int netSignal: 0
    property string netDevice: ""
    property string netIp: ""
    property string _lastRouteSig: ""
    property var wifiNetworks: []
    property bool wifiScanning: false
    property string wifiConnectingSsid: ""
    property string wifiPasswordSsid: ""
    property string wifiStatusMessage: ""
    property bool _wifiRescanActive: false

    FileView {
        id: wirelessFile
        path: "/proc/net/wireless"
        printErrors: false
        onLoaded: {
            const l = text().trim().split("\n");
            if (l.length >= 3) {
                const c = l[2].trim().split(/\s+/);
                if (c.length >= 3) root.netSignal = Math.min(100, Math.max(0, Math.round(parseFloat(c[2]) * 100 / 70)));
            }
        }
    }
    FileView {
        id: routeFile
        path: "/proc/net/route"
        printErrors: false
        onLoaded: {
            const s = text().trim();
            if (root._lastRouteSig !== "" && s !== root._lastRouteSig && !nmProc.running) nmProc.running = true;
            root._lastRouteSig = s;
        }
    }
    Process {
        id: nmRadioProc
        command: ["nmcli", "radio", "wifi"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const v = this.text.trim().toLowerCase();
                if (v === "enabled" || v === "disabled") root.wifiEnabled = (v === "enabled");
            }
        }
    }
    Process {
        id: nmProc
        command: ["nmcli", "-t", "-f", "GENERAL.TYPE,GENERAL.STATE,GENERAL.CONNECTION,GENERAL.DEVICE,IP4.ADDRESS", "device", "show"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                let fType = "none", fName = "", fDev = "", fIp = "";
                this.text.trim().split(/\n\s*\n/).forEach(function(b) {
                    const t = (b.match(/^GENERAL\.TYPE:(.*)$/m) || [])[1] || "";
                    const st = (b.match(/^GENERAL\.STATE:(.*)$/m) || [])[1] || "";
                    if ((t === "ethernet" || t === "wifi") && st.indexOf("100") === 0 && (t === "ethernet" || fType === "none")) {
                        fType = t;
                        fName = ((b.match(/^GENERAL\.CONNECTION:(.*)$/m) || [])[1] || (t === "ethernet" ? "Wired" : "Wi-Fi")).trim();
                        fDev = ((b.match(/^GENERAL\.DEVICE:(.*)$/m) || [])[1] || "").trim();
                        fIp = (((b.match(/^IP4\.ADDRESS\[1\]:(.*)$/m) || [])[1] || "").split("/")[0] || "").trim();
                    }
                });
                root.netConnected = fType !== "none";
                root.netType = fType;
                root.netSsid = fName;
                root.netDevice = fDev;
                root.netIp = fIp;
                if (fType !== "wifi") root.netSignal = 0;
            }
        }
    }

    function _parseNmcliFields(line) {
        const fields = [];
        let cur = "";
        for (let i = 0; i < line.length; i++) {
            const ch = line[i];
            if (ch === "\\" && i + 1 < line.length) {
                cur += line[i + 1];
                i++;
            } else if (ch === ":") {
                fields.push(cur);
                cur = "";
            } else {
                cur += ch;
            }
        }
        fields.push(cur);
        return fields;
    }

    Process {
        id: wifiScanProc
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "device", "wifi", "list", "--rescan", root._wifiRescanActive ? "yes" : "no"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                root.wifiScanning = false;
                root._wifiRescanActive = false;
                const bySsid = {};
                let activeSsid = "";
                let activeSig = 0;
                const lines = this.text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const raw = lines[i].trim();
                    if (!raw) continue;
                    const f = root._parseNmcliFields(lines[i]);
                    if (f.length < 4) continue;
                    const inUse = f[0].trim() === "*";
                    const security = f[f.length - 1].trim();
                    const signal = Math.max(0, Math.min(100, parseInt(f[f.length - 2], 10) || 0));
                    const ssid = f.slice(1, f.length - 2).join(":").trim();
                    if (!ssid) continue;
                    if (inUse) {
                        activeSsid = ssid;
                        activeSig = Math.max(activeSig, signal);
                    }
                    const existing = bySsid[ssid];
                    if (!existing || inUse || (!existing.inUse && signal > existing.signal)) {
                        bySsid[ssid] = {
                            ssid: ssid,
                            inUse: Boolean(existing && existing.inUse) || inUse,
                            signal: existing && existing.inUse && !inUse ? Math.max(existing.signal, signal) : signal,
                            security: security || "Open",
                            secured: security !== "" && security !== "--"
                        };
                    }
                }
                if (activeSsid !== "") {
                    root.netConnected = true;
                    if (root.netType === "none" || root.netType === "wifi") {
                        root.netType = "wifi";
                        root.netSsid = activeSsid;
                    }
                    if (activeSig > 0 && root.netSignal <= 0) {
                        root.netSignal = activeSig;
                    }
                }
                const list = Object.keys(bySsid).map(function(k) { return bySsid[k]; });
                list.sort(function(a, b) {
                    if (a.inUse !== b.inUse) return a.inUse ? -1 : 1;
                    return b.signal - a.signal;
                });
                root.wifiNetworks = list;
            }
        }
        onExited: function(code) {
            if (code !== 0) {
                root.wifiScanning = false;
                root._wifiRescanActive = false;
            }
        }
    }

    property string _pendingWifiSsid: ""
    property string _pendingWifiPassword: ""
    property bool _pendingWifiHadPassword: false

    Process {
        id: wifiConnectProc
        command: [
            "sh", "-c",
            root._safePathCmd +
            "ssid=\"$1\"; pass=\"$2\"; has_pass=\"$3\"; " +
            "if [ \"$has_pass\" = \"1\" ]; then " +
            "  out=\"$(timeout 25 nmcli device wifi connect \"$ssid\" password \"$pass\" 2>&1)\"; rc=$?; " +
            "  if [ \"$rc\" -ne 0 ] && printf '%s\\n' \"$out\" | grep -qiE 'property is missing|key-mgmt'; then " +
            "    nmcli connection delete \"$ssid\" >/dev/null 2>&1 || true; " +
            "    out=\"$(timeout 25 nmcli device wifi connect \"$ssid\" password \"$pass\" 2>&1)\"; rc=$?; " +
            "  fi; " +
            "else " +
            "  out=\"$(timeout 20 nmcli device wifi connect \"$ssid\" 2>&1)\"; rc=$?; " +
            "fi; " +
            "printf '%s\\n__WIFI_RC:%d__\\n' \"$out\" \"$rc\"",
            "--",
            root._pendingWifiSsid,
            root._pendingWifiPassword,
            root._pendingWifiHadPassword ? "1" : "0"
        ]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const raw = this.text || "";
                const target = root.wifiConnectingSsid || root._pendingWifiSsid;
                const hadPass = root._pendingWifiHadPassword;
                root.wifiConnectingSsid = "";
                root._pendingWifiPassword = "";
                root._pendingWifiHadPassword = false;

                const rcMatch = raw.match(/__WIFI_RC:(\d+)__/);
                const rc = rcMatch ? parseInt(rcMatch[1], 10) : 1;
                const cleanOut = raw.replace(/__WIFI_RC:\d+__/g, "").trim();
                const hasErrorLine = /(?:^|\n)\s*Error:/i.test(cleanOut);

                if (rc === 0 && !hasErrorLine) {
                    root.wifiPasswordSsid = "";
                    root.wifiStatusMessage = "Connected to " + target;
                    root.refreshNetNow();
                    root.refreshWifiScan(false);
                    wifiMsgClearTimer.restart();
                    return;
                }

                const needsSecrets = /secrets were required|no secrets|property is missing|802-11-wireless-security|psk|password|authentication required|encryption key/i.test(cleanOut);
                let netSecured = false;
                for (let i = 0; i < root.wifiNetworks.length; i++) {
                    if (root.wifiNetworks[i] && root.wifiNetworks[i].ssid === target) {
                        netSecured = Boolean(root.wifiNetworks[i].secured);
                        break;
                    }
                }

                if (needsSecrets || (!hadPass && netSecured)) {
                    root.wifiPasswordSsid = target;
                    root.wifiStatusMessage = hadPass
                        ? "Passphrase rejected — retry or click Setup"
                        : ("Passphrase required for " + target);
                    wifiMsgClearTimer.stop();
                } else {
                    root.wifiStatusMessage = "Could not join " + target + " — click Setup";
                    wifiMsgClearTimer.restart();
                }
            }
        }
        onExited: function(code) {
            if (code !== 0 && root.wifiConnectingSsid !== "" && root.wifiPasswordSsid === "") {
                root.wifiConnectingSsid = "";
            }
        }
    }
    Timer {
        id: wifiMsgClearTimer
        interval: 4500
        repeat: false
        onTriggered: {
            if (root.wifiPasswordSsid === "") {
                root.wifiStatusMessage = "";
            }
        }
    }

    function toggleWifiRadio() {
        const nextState = !root.wifiEnabled;
        root.wifiEnabled = nextState;
        if (!nextState) {
            root.wifiNetworks = [];
            root.wifiPasswordSsid = "";
            root.wifiStatusMessage = "";
        }
        Quickshell.execDetached(["nmcli", "radio", "wifi", nextState ? "on" : "off"]);
        wifiRadioSyncTimer.restart();
    }
    Timer {
        id: wifiRadioSyncTimer
        interval: 900
        repeat: false
        onTriggered: {
            root.refreshNetNow();
            if (root.wifiEnabled) root.refreshWifiScan(true);
        }
    }
    function refreshWifiScan(forceRescan) {
        if (!nmRadioProc.running) nmRadioProc.running = true;
        if (!root.wifiEnabled) return;
        if (wifiScanProc.running) return;
        root._wifiRescanActive = Boolean(forceRescan);
        root.wifiScanning = true;
        wifiScanProc.running = true;
    }
    function connectWifi(ssid, password) {
        const s = String(ssid || "").trim();
        if (!s || wifiConnectProc.running) return;
        const pass = password !== undefined && password !== null ? String(password) : "";
        const hasPass = pass.length > 0;
        if (!hasPass && root.wifiPasswordSsid !== "" && root.wifiPasswordSsid !== s) {
            root.wifiPasswordSsid = "";
        }
        wifiMsgClearTimer.stop();
        root._pendingWifiSsid = s;
        root._pendingWifiPassword = pass;
        root._pendingWifiHadPassword = hasPass;
        root.wifiConnectingSsid = s;
        root.wifiStatusMessage = "Connecting to " + s + "…";
        wifiConnectProc.running = true;
    }
    function cancelWifiPassword() {
        root.wifiPasswordSsid = "";
        if (root.wifiConnectingSsid === "") {
            root.wifiStatusMessage = "";
        }
    }
    function openWifiAuthEditor() {
        root.wifiPasswordSsid = "";
        _runBin("if command -v impala >/dev/null 2>&1 && ! command -v nm-connection-editor >/dev/null 2>&1; then kitty --class floating-tui -e impala; elif command -v nm-connection-editor >/dev/null 2>&1; then nm-connection-editor; else kitty --class floating-tui -e impala; fi");
        netPostTuiTimer.restart();
    }

    IpcHandler {
        target: "wifi"
        function status(): string {
            return JSON.stringify({
                enabled: root.wifiEnabled,
                connected: root.netConnected,
                type: root.netType,
                ssid: root.netSsid,
                signal: root.netSignal,
                ip: root.netIp,
                scanning: root.wifiScanning,
                connectingSsid: root.wifiConnectingSsid,
                passwordSsid: root.wifiPasswordSsid,
                statusMessage: root.wifiStatusMessage,
                networks: root.wifiNetworks
            });
        }
        function scan(): string { root.refreshWifiScan(true); return "scanning"; }
        function connect(ssid: string): string { root.connectWifi(ssid, ""); return "connecting"; }
        function promptPassword(ssid: string): string {
            const s = String(ssid || "").trim();
            if (!s) return "empty";
            root.wifiPasswordSsid = s;
            root.wifiStatusMessage = "Passphrase required for " + s;
            return "prompting";
        }
    }

    // 11. Bluetooth via combined bluetoothctl + Quickshell.Bluetooth backend
    property bool _btCtlAvailable: false
    property bool _btCtlPowered: false
    property bool _btCtlDiscovering: false
    property string _btCtlAdapterName: "Bluetooth"
    property var _btCtlDevices: []
    property bool _btPollQueued: false

    property bool btScanning: false
    property bool btRepairing: false
    property string btStatusMessage: ""
    property string btKeyMissingMac: ""
    property bool _btKeyMissingSimulated: false
    property string btBusyMac: ""
    property string btBusyAction: ""

    readonly property bool btAvailable: Bluetooth.defaultAdapter !== null || root._btCtlAvailable
    readonly property bool btEnabled: Bluetooth.defaultAdapter !== null ? Bluetooth.defaultAdapter.enabled : root._btCtlPowered
    readonly property bool btDiscovering: root.btScanning || root.btRepairing || root._btCtlDiscovering || (Bluetooth.defaultAdapter !== null && Bluetooth.defaultAdapter.discovering)
    readonly property string btAdapterName: (Bluetooth.defaultAdapter !== null && Bluetooth.defaultAdapter.name) ? Bluetooth.defaultAdapter.name : (root._btCtlAdapterName || "Bluetooth")

    function _normalizeBtMac(rawMac) {
        const m = String(rawMac || "").trim().toUpperCase();
        return /^([0-9A-F]{2}:){5}[0-9A-F]{2}$/.test(m) ? m : "";
    }

    function _btGlyphFor(iconName, isConn) {
        const ic = String(iconName || "").toLowerCase();
        if (ic.indexOf("headset") !== -1 || ic.indexOf("headphone") !== -1) return "󰋋";
        if (ic.indexOf("audio") !== -1 || ic.indexOf("speaker") !== -1 || ic.indexOf("card") !== -1) return "󰓃";
        if (ic.indexOf("keyboard") !== -1) return "󰌌";
        if (ic.indexOf("mouse") !== -1 || ic.indexOf("pointing") !== -1) return "󰍽";
        if (ic.indexOf("gaming") !== -1 || ic.indexOf("joypad") !== -1 || ic.indexOf("gamepad") !== -1) return "󰊗";
        if (ic.indexOf("phone") !== -1) return "󰄜";
        return isConn ? "󰂱" : "";
    }

    function _btDeviceLabel(mac) {
        const norm = root._normalizeBtMac(mac);
        const list = root.btDevices || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].mac === norm && list[i].name) return String(list[i].name);
        }
        return norm || "device";
    }

    readonly property var btDevices: {
        const byMac = {};
        const ctlList = root._btCtlDevices || [];
        for (let i = 0; i < ctlList.length; i++) {
            const c = ctlList[i];
            if (!c || !c.mac) continue;
            byMac[c.mac] = {
                mac: c.mac,
                address: c.mac,
                name: c.name || c.mac,
                paired: Boolean(c.paired),
                connected: Boolean(c.connected),
                trusted: Boolean(c.trusted),
                icon: c.icon || "",
                battery: (typeof c.battery === "number" && c.battery >= 0) ? c.battery : -1
            };
        }

        const qsRaw = (Bluetooth.devices && Bluetooth.devices.values) ? Bluetooth.devices.values : [];
        for (let j = 0; j < qsRaw.length; j++) {
            const d = qsRaw[j];
            if (!d) continue;
            const mac = root._normalizeBtMac(d.address);
            if (!mac) continue;
            const qsPaired = Boolean(d.paired || d.bonded);
            const qsConn = Boolean(d.connected);
            const qsTrusted = Boolean(d.trusted);
            const qsName = String(d.name || d.deviceName || "").trim();
            const qsBat = (d.batteryAvailable && d.battery >= 0)
                ? (d.battery <= 1.0 ? Math.round(d.battery * 100) : Math.round(d.battery))
                : -1;
            const existing = byMac[mac];
            if (existing) {
                existing.paired = existing.paired || qsPaired;
                existing.connected = existing.connected || qsConn;
                existing.trusted = existing.trusted || qsTrusted;
                if ((!existing.name || existing.name === mac) && qsName !== "") existing.name = qsName;
                if (!existing.icon && d.icon) existing.icon = String(d.icon);
                if (existing.battery < 0 && qsBat >= 0) existing.battery = qsBat;
            } else {
                const isAnon = !qsPaired && !qsConn && !qsTrusted && (qsName === "" || qsName.toUpperCase().replace(/-/g, ":") === mac);
                if (!isAnon) {
                    byMac[mac] = {
                        mac: mac,
                        address: mac,
                        name: qsName || mac,
                        paired: qsPaired,
                        connected: qsConn,
                        trusted: qsTrusted,
                        icon: d.icon ? String(d.icon) : "",
                        battery: qsBat
                    };
                }
            }
        }

        const keyMac = root.btKeyMissingMac;
        const out = Object.keys(byMac).map(function(m) {
            const it = byMac[m];
            return {
                mac: it.mac,
                address: it.mac,
                name: it.name || it.mac,
                paired: it.paired,
                connected: it.connected,
                trusted: it.trusted,
                icon: it.icon || "bluetooth",
                glyph: root._btGlyphFor(it.icon, it.connected),
                battery: it.battery,
                batteryAvailable: it.battery >= 0
            };
        });

        out.sort(function(a, b) {
            if (a.connected !== b.connected) return a.connected ? -1 : 1;
            const aKey = (keyMac !== "" && a.mac === keyMac);
            const bKey = (keyMac !== "" && b.mac === keyMac);
            if (aKey !== bKey) return aKey ? -1 : 1;
            if (a.paired !== b.paired) return a.paired ? -1 : 1;
            return String(a.name).localeCompare(String(b.name));
        });
        return out;
    }

    readonly property var btAllDevices: root.btDevices
    readonly property var btConnectedDevices: root.btDevices.filter(function(d) { return d && d.connected; })
    readonly property int btConnectedCount: btConnectedDevices.length
    readonly property string btPrimaryDeviceLabel: {
        if (!root.btEnabled) return "Off";
        if (root.btBusyMac !== "") {
            if (root.btBusyAction === "repairing") return "Re-pairing…";
            if (root.btBusyAction === "pairing") return "Pairing…";
            if (root.btBusyAction === "removing") return "Removing…";
            if (root.btBusyAction === "disconnecting") return "Disconnecting…";
            return "Connecting…";
        }
        if (root.btScanning) return "Scanning…";
        if (btConnectedDevices.length === 0) {
            if (root.btKeyMissingMac !== "") return "Key missing · Re-pair";
            return "On · Idle";
        }
        const d = btConnectedDevices[0];
        const nm = d.name || d.mac || "Connected";
        const bat = d.battery >= 0 ? (" · " + d.battery + "%") : "";
        return nm + bat;
    }
    readonly property string btConnectedSummary: btConnectedDevices.map(function(d) {
        return (d.name || d.mac) + (d.battery >= 0 ? (" (" + d.battery + "%)") : "");
    }).join("\n")

    function _parseBtDeviceSection(secText) {
        const map = {};
        if (!secText) return map;
        const lines = secText.split("\n");
        for (let i = 0; i < lines.length; i++) {
            const m = lines[i].match(/^Device\s+(([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2})\s*(.*)$/);
            if (!m) continue;
            const mac = m[1].toUpperCase();
            const nm = String(m[3] || "").trim();
            map[mac] = nm;
        }
        return map;
    }

    Process {
        id: btPollProc
        command: [
            "sh", "-c",
            root._safePathCmd +
            "echo '===SHOW==='; timeout 3 bluetoothctl show 2>/dev/null || true; " +
            "echo '===ALL==='; timeout 3 bluetoothctl devices 2>/dev/null || true; " +
            "echo '===PAIRED==='; timeout 3 bluetoothctl devices Paired 2>/dev/null || true; " +
            "echo '===CONNECTED==='; timeout 3 bluetoothctl devices Connected 2>/dev/null || true; " +
            "echo '===TRUSTED==='; timeout 3 bluetoothctl devices Trusted 2>/dev/null || true; " +
            "echo '===INFO==='; " +
            "{ timeout 3 bluetoothctl devices Paired 2>/dev/null || true; timeout 3 bluetoothctl devices Connected 2>/dev/null || true; } " +
            "| awk '/^Device / {print $2}' | sort -u | while read -r m; do " +
            "  [ -n \"$m\" ] || continue; " +
            "  echo \"---DEV $m---\"; " +
            "  timeout 2 bluetoothctl info \"$m\" 2>/dev/null || true; " +
            "done"
        ]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const raw = this.text || "";
                const sShow = (raw.split("===SHOW===")[1] || "").split("===ALL===")[0] || "";
                const sAll = (raw.split("===ALL===")[1] || "").split("===PAIRED===")[0] || "";
                const sPaired = (raw.split("===PAIRED===")[1] || "").split("===CONNECTED===")[0] || "";
                const sConn = (raw.split("===CONNECTED===")[1] || "").split("===TRUSTED===")[0] || "";
                const sTrust = (raw.split("===TRUSTED===")[1] || "").split("===INFO===")[0] || "";
                const sInfo = raw.split("===INFO===")[1] || "";

                const hasCtrl = /^Controller\s+([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/m.test(sShow);
                root._btCtlAvailable = hasCtrl;
                if (hasCtrl) {
                    const pwrM = sShow.match(/^\s*Powered:\s*(yes|no)/mi);
                    if (pwrM) root._btCtlPowered = pwrM[1].toLowerCase() === "yes";
                    const dscM = sShow.match(/^\s*Discovering:\s*(yes|no)/mi);
                    if (dscM) root._btCtlDiscovering = dscM[1].toLowerCase() === "yes";
                    const nmM = sShow.match(/^\s*(?:Alias|Name):\s*(.+)$/mi);
                    if (nmM && nmM[1].trim() !== "") root._btCtlAdapterName = nmM[1].trim();
                }

                const allMap = root._parseBtDeviceSection(sAll);
                const pairedMap = root._parseBtDeviceSection(sPaired);
                const connMap = root._parseBtDeviceSection(sConn);
                const trustMap = root._parseBtDeviceSection(sTrust);

                const infoMap = {};
                let curMac = "";
                const infoLines = sInfo.split("\n");
                for (let i = 0; i < infoLines.length; i++) {
                    const ln = infoLines[i];
                    const hdr = ln.match(/^---DEV\s+(([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2})---/);
                    if (hdr) {
                        curMac = hdr[1].toUpperCase();
                        if (!infoMap[curMac]) {
                            infoMap[curMac] = { name: "", icon: "", paired: false, connected: false, trusted: false, battery: -1 };
                        }
                        continue;
                    }
                    if (!curMac || !infoMap[curMac]) continue;
                    const inf = infoMap[curMac];
                    let m;
                    if ((m = ln.match(/^\s*Alias:\s*(.+)$/))) {
                        if (m[1].trim() !== "") inf.name = m[1].trim();
                    } else if ((m = ln.match(/^\s*Name:\s*(.+)$/))) {
                        if (!inf.name && m[1].trim() !== "") inf.name = m[1].trim();
                    } else if ((m = ln.match(/^\s*Icon:\s*(\S+)/))) {
                        inf.icon = m[1].trim();
                    } else if ((m = ln.match(/^\s*Paired:\s*(yes|no)/i))) {
                        inf.paired = m[1].toLowerCase() === "yes";
                    } else if ((m = ln.match(/^\s*Connected:\s*(yes|no)/i))) {
                        inf.connected = m[1].toLowerCase() === "yes";
                    } else if ((m = ln.match(/^\s*Trusted:\s*(yes|no)/i))) {
                        inf.trusted = m[1].toLowerCase() === "yes";
                    } else if ((m = ln.match(/Battery Percentage:.*\((\d+)\)/i))) {
                        inf.battery = Math.max(0, Math.min(100, parseInt(m[1], 10) || 0));
                    }
                }

                const seenMacs = {};
                [allMap, pairedMap, connMap, trustMap, infoMap].forEach(function(mp) {
                    Object.keys(mp).forEach(function(k) { seenMacs[k] = true; });
                });

                const parsed = [];
                Object.keys(seenMacs).forEach(function(mac) {
                    const inf = infoMap[mac] || null;
                    const paired = Object.prototype.hasOwnProperty.call(pairedMap, mac) || Boolean(inf && inf.paired);
                    const connected = Object.prototype.hasOwnProperty.call(connMap, mac) || Boolean(inf && inf.connected);
                    const trusted = Object.prototype.hasOwnProperty.call(trustMap, mac) || Boolean(inf && inf.trusted);
                    const rawName = String((inf && inf.name) || allMap[mac] || pairedMap[mac] || connMap[mac] || "").trim();
                    const isAnonUnpaired = !paired && !connected && !trusted
                        && (rawName === "" || rawName.toUpperCase().replace(/-/g, ":") === mac);
                    if (isAnonUnpaired) return;

                    if (connected && root.btKeyMissingMac === mac && !root._btKeyMissingSimulated) {
                        root.btKeyMissingMac = "";
                        if (root.btStatusMessage.indexOf("Link key missing") === 0) {
                            root.btStatusMessage = "";
                        }
                    }

                    parsed.push({
                        mac: mac,
                        name: rawName || mac,
                        paired: paired,
                        connected: connected,
                        trusted: trusted,
                        icon: (inf && inf.icon) ? inf.icon : "",
                        battery: (inf && inf.battery >= 0) ? inf.battery : -1
                    });
                });

                root._btCtlDevices = parsed;
            }
        }
        onExited: {
            if (root._btPollQueued) {
                root._btPollQueued = false;
                btPollRequeueTimer.restart();
            }
        }
    }
    Timer {
        id: btPollRequeueTimer
        interval: 150
        repeat: false
        onTriggered: root.refreshBluetoothDevices()
    }

    function refreshBluetoothDevices() {
        if (btPollProc.running) {
            root._btPollQueued = true;
            return;
        }
        btPollProc.running = true;
    }

    // Active 15s bluetoothctl scan with live 2s polling so pairing-mode headphones always appear
    Process {
        id: btScanProc
        command: [
            "sh", "-c",
            root._safePathCmd +
            "bluetoothctl power on >/dev/null 2>&1 || true; " +
            "exec bluetoothctl --timeout 15 scan on"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                if (/\[(NEW|CHG)\]\s+Device\s+/i.test(line)) {
                    root.refreshBluetoothDevices();
                }
            }
        }
        onExited: {
            root.btScanning = false;
            if (root.btStatusMessage === "Scanning for nearby devices…") {
                root.btStatusMessage = "";
            }
            root.refreshBluetoothDevices();
        }
    }

    Timer {
        id: btScanRefreshTimer
        interval: 2000
        running: root.btScanning || root.btRepairing
        repeat: true
        onTriggered: root.refreshBluetoothDevices()
    }

    Timer {
        id: btExpandedPollTimer
        interval: 3500
        running: root.islandExpanded && (root.islandMode === "bt" || root.islandMode === "network" || root.islandMode === "wifi" || root.islandMode === "hub")
        repeat: true
        onTriggered: root.refreshBluetoothDevices()
    }

    Timer {
        id: btMsgClearTimer
        interval: 5000
        repeat: false
        onTriggered: {
            if (root.btKeyMissingMac === "" && root.btBusyMac === "" && !root.btRepairing) {
                root.btStatusMessage = "";
            }
        }
    }

    function btStartScan() {
        if (root.btRepairing) return;
        if (!root.btEnabled) {
            if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = true;
            root._btCtlPowered = true;
            Quickshell.execDetached(["bluetoothctl", "power", "on"]);
        }
        if (!btScanProc.running) {
            root.btScanning = true;
            if (root.btKeyMissingMac === "") {
                root.btStatusMessage = "Scanning for nearby devices…";
            }
            btScanProc.running = true;
        }
        root.refreshBluetoothDevices();
    }

    function btStopScan() {
        if (btScanProc.running) {
            btScanProc.running = false;
        }
        root.btScanning = false;
        root._runBin("bluetoothctl scan off >/dev/null 2>&1 || true");
        if (root.btStatusMessage === "Scanning for nearby devices…") {
            root.btStatusMessage = "";
        }
        root.refreshBluetoothDevices();
    }

    function btToggleScan() {
        if (root.btScanning || btScanProc.running) {
            root.btStopScan();
        } else {
            root.btStartScan();
        }
    }

    function toggleBluetoothScan() {
        root.btToggleScan();
    }

    function toggleBluetoothPower() {
        const targetOn = !root.btEnabled;
        if (!targetOn) {
            root.btStopScan();
            root.btKeyMissingMac = "";
            root.btStatusMessage = "";
        }
        if (Bluetooth.defaultAdapter) {
            Bluetooth.defaultAdapter.enabled = targetOn;
        }
        root._btCtlPowered = targetOn;
        Quickshell.execDetached(["bluetoothctl", "power", targetOn ? "on" : "off"]);
        btPowerSyncTimer.restart();
    }
    Timer {
        id: btPowerSyncTimer
        interval: 550
        repeat: false
        onTriggered: root.refreshBluetoothDevices()
    }

    // Connect / Pair+Trust+Connect / Disconnect / Forget action runner
    property string _btPendingCmdType: ""
    property string _btPendingMac: ""
    property string _btPendingLabel: ""

    Process {
        id: btActionProc
        command: [
            "sh", "-c",
            root._safePathCmd +
            "op=\"$1\"; mac=\"$2\"; " +
            "if [ \"$op\" = \"connect\" ]; then " +
            "  bluetoothctl power on >/dev/null 2>&1 || true; " +
            "  out=\"$(timeout 12 bluetoothctl connect \"$mac\" 2>&1)\"; rc=$?; " +
            "  printf '%s\\n' \"$out\"; " +
            "  if [ \"$rc\" -eq 0 ] && printf '%s\\n' \"$out\" | grep -qi 'Connection successful'; then " +
            "    bluetoothctl trust \"$mac\" >/dev/null 2>&1 || true; " +
            "    printf '__BT_RES:CONNECTED__\\n'; " +
            "  elif printf '%s\\n' \"$out\" | grep -qiE 'br-connection-key-missing|key-missing|key missing|pin or key missing|authenticationfailed|authentication failed|authenticationrejected'; then " +
            "    printf '__BT_RES:KEY_MISSING__\\n'; " +
            "  elif journalctl -u bluetooth --since '-12 sec' --no-pager 2>/dev/null | grep -Fi \"$mac\" | grep -qi 'Permission denied'; then " +
            "    printf '__BT_RES:KEY_MISSING__\\n'; " +
            "  elif bluetoothctl info \"$mac\" 2>/dev/null | grep -q 'Connected: yes'; then " +
            "    bluetoothctl trust \"$mac\" >/dev/null 2>&1 || true; " +
            "    printf '__BT_RES:CONNECTED__\\n'; " +
            "  else " +
            "    printf '__BT_RES:CONNECT_FAILED__\\n'; " +
            "  fi; " +
            "elif [ \"$op\" = \"pair\" ]; then " +
            "  bluetoothctl power on >/dev/null 2>&1 || true; " +
            "  bluetoothctl pairable on >/dev/null 2>&1 || true; " +
            "  { " +
            "    printf 'agent on\\ndefault-agent\\npair %s\\n' \"$mac\"; " +
            "    i=0; " +
            "    while [ \"$i\" -lt 24 ]; do " +
            "      if bluetoothctl info \"$mac\" 2>/dev/null | grep -q 'Paired: yes'; then break; fi; " +
            "      sleep 0.5; i=$((i + 1)); " +
            "    done; " +
            "    printf 'trust %s\\nconnect %s\\n' \"$mac\" \"$mac\"; " +
            "    j=0; " +
            "    while [ \"$j\" -lt 12 ]; do " +
            "      if bluetoothctl info \"$mac\" 2>/dev/null | grep -q 'Connected: yes'; then break; fi; " +
            "      sleep 0.5; j=$((j + 1)); " +
            "    done; " +
            "    printf 'quit\\n'; " +
            "  } | bluetoothctl --timeout 20 2>&1; " +
            "  if ! bluetoothctl info \"$mac\" 2>/dev/null | grep -q 'Connected: yes'; then " +
            "    if bluetoothctl info \"$mac\" 2>/dev/null | grep -q 'Paired: yes'; then " +
            "      bluetoothctl trust \"$mac\" >/dev/null 2>&1 || true; " +
            "      timeout 8 bluetoothctl connect \"$mac\" 2>&1 || true; " +
            "    fi; " +
            "  fi; " +
            "  if bluetoothctl info \"$mac\" 2>/dev/null | grep -q 'Connected: yes'; then " +
            "    printf '__BT_RES:PAIRED_CONNECTED__\\n'; " +
            "  elif bluetoothctl info \"$mac\" 2>/dev/null | grep -q 'Paired: yes'; then " +
            "    printf '__BT_RES:PAIRED_ONLY__\\n'; " +
            "  else " +
            "    printf '__BT_RES:PAIR_FAILED__\\n'; " +
            "  fi; " +
            "elif [ \"$op\" = \"disconnect\" ]; then " +
            "  timeout 8 bluetoothctl disconnect \"$mac\" 2>&1 || true; " +
            "  printf '__BT_RES:DISCONNECTED__\\n'; " +
            "elif [ \"$op\" = \"remove\" ]; then " +
            "  timeout 6 bluetoothctl disconnect \"$mac\" >/dev/null 2>&1 || true; " +
            "  out=\"$(timeout 8 bluetoothctl remove \"$mac\" 2>&1)\"; " +
            "  printf '%s\\n__BT_RES:REMOVED__\\n' \"$out\"; " +
            "fi",
            "--",
            root._btPendingCmdType,
            root._btPendingMac
        ]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const raw = this.text || "";
                const mac = root._btPendingMac;
                const label = root._btPendingLabel || mac;
                root.btBusyMac = "";
                root.btBusyAction = "";

                if (raw.indexOf("__BT_RES:KEY_MISSING__") !== -1) {
                    root.btKeyMissingMac = mac;
                    root.btStatusMessage = "Link key missing — put device in pairing mode, then click Re-pair";
                    btMsgClearTimer.stop();
                } else if (raw.indexOf("__BT_RES:CONNECTED__") !== -1) {
                    if (root.btKeyMissingMac === mac) root.btKeyMissingMac = "";
                    root.btStatusMessage = "Connected to " + label;
                    btMsgClearTimer.restart();
                } else if (raw.indexOf("__BT_RES:PAIRED_CONNECTED__") !== -1) {
                    if (root.btKeyMissingMac === mac) root.btKeyMissingMac = "";
                    root.btStatusMessage = "Paired & connected to " + label;
                    btMsgClearTimer.restart();
                } else if (raw.indexOf("__BT_RES:PAIRED_ONLY__") !== -1) {
                    if (root.btKeyMissingMac === mac) root.btKeyMissingMac = "";
                    root.btStatusMessage = "Paired with " + label + " — click Connect";
                    btMsgClearTimer.restart();
                } else if (raw.indexOf("__BT_RES:DISCONNECTED__") !== -1) {
                    root.btStatusMessage = "Disconnected " + label;
                    btMsgClearTimer.restart();
                } else if (raw.indexOf("__BT_RES:REMOVED__") !== -1) {
                    if (root.btKeyMissingMac === mac) root.btKeyMissingMac = "";
                    root._btCtlDevices = (root._btCtlDevices || []).filter(function(d) { return d && d.mac !== mac; });
                    root.btStatusMessage = "Forgot " + label;
                    btMsgClearTimer.restart();
                } else if (raw.indexOf("__BT_RES:PAIR_FAILED__") !== -1) {
                    root.btStatusMessage = "Pairing failed — ensure " + label + " is in pairing mode";
                    btMsgClearTimer.restart();
                } else {
                    root.btStatusMessage = "Could not connect to " + label + " (check power/range)";
                    btMsgClearTimer.restart();
                }

                root.refreshBluetoothDevices();
            }
        }
        onExited: {
            if (root.btBusyMac !== "" && !btRepairProc.running) {
                root.btBusyMac = "";
                root.btBusyAction = "";
            }
        }
    }

    // One-click br-connection-key-missing auto-repair: remove -> 15s scan -> pair -> trust -> connect
    property string _btRepairTargetMac: ""
    property string _btRepairTargetLabel: ""

    Process {
        id: btRepairProc
        command: [
            "sh", "-c",
            root._safePathCmd +
            "mac=\"$1\"; " +
            "echo 'STATUS:Removing stale link key…'; " +
            "bluetoothctl power on >/dev/null 2>&1 || true; " +
            "bluetoothctl pairable on >/dev/null 2>&1 || true; " +
            "timeout 5 bluetoothctl disconnect \"$mac\" >/dev/null 2>&1 || true; " +
            "timeout 6 bluetoothctl remove \"$mac\" >/dev/null 2>&1 || true; " +
            "echo 'STATUS:Scanning 15s — keep headphones in pairing mode…'; " +
            "bluetoothctl --timeout 15 scan on >/dev/null 2>&1 & " +
            "scan_pid=$!; " +
            "seen=0; k=0; " +
            "while [ \"$k\" -lt 30 ]; do " +
            "  if bluetoothctl devices 2>/dev/null | grep -qiF \"$mac\"; then seen=1; break; fi; " +
            "  sleep 0.5; k=$((k + 1)); " +
            "done; " +
            "if [ \"$seen\" -eq 0 ]; then " +
            "  kill \"$scan_pid\" >/dev/null 2>&1 || true; " +
            "  echo '__REPAIR_RES:NOT_FOUND__'; " +
            "  exit 0; " +
            "fi; " +
            "echo 'STATUS:Found device — pairing, trusting & connecting…'; " +
            "sleep 0.6; " +
            "{ " +
            "  printf 'agent on\\ndefault-agent\\npair %s\\n' \"$mac\"; " +
            "  i=0; " +
            "  while [ \"$i\" -lt 24 ]; do " +
            "    if bluetoothctl info \"$mac\" 2>/dev/null | grep -q 'Paired: yes'; then break; fi; " +
            "    sleep 0.5; i=$((i + 1)); " +
            "  done; " +
            "  printf 'trust %s\\nconnect %s\\n' \"$mac\" \"$mac\"; " +
            "  j=0; " +
            "  while [ \"$j\" -lt 12 ]; do " +
            "    if bluetoothctl info \"$mac\" 2>/dev/null | grep -q 'Connected: yes'; then break; fi; " +
            "    sleep 0.5; j=$((j + 1)); " +
            "  done; " +
            "  printf 'quit\\n'; " +
            "} | bluetoothctl --timeout 20 >/dev/null 2>&1; " +
            "kill \"$scan_pid\" >/dev/null 2>&1 || true; " +
            "if ! bluetoothctl info \"$mac\" 2>/dev/null | grep -q 'Connected: yes'; then " +
            "  if bluetoothctl info \"$mac\" 2>/dev/null | grep -q 'Paired: yes'; then " +
            "    bluetoothctl trust \"$mac\" >/dev/null 2>&1 || true; " +
            "    timeout 8 bluetoothctl connect \"$mac\" >/dev/null 2>&1 || true; " +
            "  fi; " +
            "fi; " +
            "if bluetoothctl info \"$mac\" 2>/dev/null | grep -q 'Connected: yes'; then " +
            "  echo '__REPAIR_RES:CONNECTED__'; " +
            "elif bluetoothctl info \"$mac\" 2>/dev/null | grep -q 'Paired: yes'; then " +
            "  echo '__REPAIR_RES:PAIRED__'; " +
            "else " +
            "  echo '__REPAIR_RES:FAILED__'; " +
            "fi",
            "--",
            root._btRepairTargetMac
        ]
        stdout: SplitParser {
            onRead: function(line) {
                const s = String(line || "").trim();
                const label = root._btRepairTargetLabel || root._btRepairTargetMac;
                if (s.indexOf("STATUS:") === 0) {
                    root.btStatusMessage = s.slice(7);
                    root.refreshBluetoothDevices();
                } else if (s === "__REPAIR_RES:CONNECTED__") {
                    root.btKeyMissingMac = "";
                    root.btStatusMessage = "Re-paired & connected to " + label;
                    btMsgClearTimer.restart();
                } else if (s === "__REPAIR_RES:PAIRED__") {
                    root.btKeyMissingMac = "";
                    root.btStatusMessage = "Re-paired " + label + " — click Connect";
                    btMsgClearTimer.restart();
                } else if (s === "__REPAIR_RES:NOT_FOUND__") {
                    root.btKeyMissingMac = "";
                    root.btStatusMessage = label + " not seen — put in pairing mode & click Scan";
                    btMsgClearTimer.restart();
                } else if (s === "__REPAIR_RES:FAILED__") {
                    root.btKeyMissingMac = "";
                    root.btStatusMessage = "Re-pair failed — put " + label + " in pairing mode & Scan";
                    btMsgClearTimer.restart();
                }
            }
        }
        onExited: {
            root.btRepairing = false;
            root.btScanning = false;
            root.btBusyMac = "";
            root.btBusyAction = "";
            root.refreshBluetoothDevices();
        }
    }

    function btConnectOrPair(macOrDev) {
        const mac = typeof macOrDev === "object" && macOrDev !== null
            ? root._normalizeBtMac(macOrDev.mac || macOrDev.address)
            : root._normalizeBtMac(macOrDev);
        if (!mac || btActionProc.running || btRepairProc.running) return;

        let isPaired = false;
        let label = mac;
        const list = root.btDevices || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].mac === mac) {
                isPaired = Boolean(list[i].paired);
                label = String(list[i].name || mac);
                break;
            }
        }

        if (btScanProc.running && !isPaired) {
            btScanProc.running = false;
            root.btScanning = false;
        }

        btMsgClearTimer.stop();
        root._btKeyMissingSimulated = false;
        if (root.btKeyMissingMac === mac) root.btKeyMissingMac = "";
        root._btPendingMac = mac;
        root._btPendingLabel = label;
        root._btPendingCmdType = isPaired ? "connect" : "pair";
        root.btBusyMac = mac;
        root.btBusyAction = isPaired ? "connecting" : "pairing";
        root.btStatusMessage = (isPaired ? "Connecting to " : "Pairing & connecting ") + label + "…";
        btActionProc.running = true;
    }

    function btDisconnect(macOrDev) {
        const mac = typeof macOrDev === "object" && macOrDev !== null
            ? root._normalizeBtMac(macOrDev.mac || macOrDev.address)
            : root._normalizeBtMac(macOrDev);
        if (!mac || btActionProc.running || btRepairProc.running) return;
        const label = root._btDeviceLabel(mac);
        btMsgClearTimer.stop();
        root._btPendingMac = mac;
        root._btPendingLabel = label;
        root._btPendingCmdType = "disconnect";
        root.btBusyMac = mac;
        root.btBusyAction = "disconnecting";
        root.btStatusMessage = "Disconnecting " + label + "…";
        btActionProc.running = true;
    }

    function btForget(macOrDev) {
        const mac = typeof macOrDev === "object" && macOrDev !== null
            ? root._normalizeBtMac(macOrDev.mac || macOrDev.address)
            : root._normalizeBtMac(macOrDev);
        if (!mac || btActionProc.running || btRepairProc.running) return;
        const label = root._btDeviceLabel(mac);
        btMsgClearTimer.stop();
        root._btKeyMissingSimulated = false;
        root._btPendingMac = mac;
        root._btPendingLabel = label;
        root._btPendingCmdType = "remove";
        root.btBusyMac = mac;
        root.btBusyAction = "removing";
        root.btStatusMessage = "Removing " + label + "…";
        btActionProc.running = true;
    }

    function btRepairDevice(macOrDev) {
        const mac = typeof macOrDev === "object" && macOrDev !== null
            ? root._normalizeBtMac(macOrDev.mac || macOrDev.address)
            : root._normalizeBtMac(macOrDev);
        if (!mac || btActionProc.running || btRepairProc.running) return;
        if (btScanProc.running) {
            btScanProc.running = false;
        }
        const label = root._btDeviceLabel(mac);
        btMsgClearTimer.stop();
        root._btKeyMissingSimulated = false;
        root._btRepairTargetMac = mac;
        root._btRepairTargetLabel = label;
        root.btRepairing = true;
        root.btScanning = true;
        root.btBusyMac = mac;
        root.btBusyAction = "repairing";
        root.btStatusMessage = "Removing stale key & scanning for " + label + "…";
        btRepairProc.running = true;
    }

    function btToggleDevice(devOrMac) {
        const mac = typeof devOrMac === "object" && devOrMac !== null
            ? root._normalizeBtMac(devOrMac.mac || devOrMac.address)
            : root._normalizeBtMac(devOrMac);
        if (!mac) return;
        if (root.btKeyMissingMac === mac) {
            root.btRepairDevice(mac);
            return;
        }
        const list = root.btDevices || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].mac === mac) {
                if (list[i].connected) root.btDisconnect(mac);
                else root.btConnectOrPair(mac);
                return;
            }
        }
        root.btConnectOrPair(mac);
    }

    function toggleBluetoothDevice(dev) {
        root.btToggleDevice(dev);
    }

    IpcHandler {
        target: "bluetooth"
        function status(): string {
            return JSON.stringify({
                available: root.btAvailable,
                enabled: root.btEnabled,
                scanning: root.btScanning,
                repairing: root.btRepairing,
                adapterName: root.btAdapterName,
                keyMissingMac: root.btKeyMissingMac,
                busyMac: root.btBusyMac,
                busyAction: root.btBusyAction,
                statusMessage: root.btStatusMessage,
                devices: root.btDevices
            });
        }
        function refresh(): string { root.refreshBluetoothDevices(); return "refreshing"; }
        function scan(): string { root.btStartScan(); return "scanning"; }
        function stopScan(): string { root.btStopScan(); return "stopped"; }
        function toggleScan(): string { root.btToggleScan(); return root.btScanning ? "scanning" : "stopped"; }
        function connect(mac: string): string { root.btConnectOrPair(mac); return "connecting"; }
        function disconnect(mac: string): string { root.btDisconnect(mac); return "disconnecting"; }
        function forget(mac: string): string { root.btForget(mac); return "removing"; }
        function repair(mac: string): string { root.btRepairDevice(mac); return "repairing"; }
        function simulateKeyMissing(mac: string): string {
            const norm = root._normalizeBtMac(mac);
            if (!norm) return "invalid-mac";
            btMsgClearTimer.stop();
            root._btKeyMissingSimulated = true;
            root.btKeyMissingMac = norm;
            root.btStatusMessage = "Link key missing — put device in pairing mode, then click Re-pair";
            return "key-missing-set";
        }
        function clearStatus(): string {
            root._btKeyMissingSimulated = false;
            root.btKeyMissingMac = "";
            root.btStatusMessage = "";
            return "cleared";
        }
    }

    // 12. Wallpaper Catalog & Switcher (~/Pictures/wallpaper + ~/.cache/wallpaper-thumbs)
    property var wallpaperItems: []
    property string currentWallpaper: ""
    readonly property string activeWallpaper: root.currentWallpaper
    property string selectedWallpaper: ""
    property int wallpaperApplyCount: 0
    property var _indexedWallMap: ({})

    function _updateWallpaperItems(nextList) {
        const cur = root.wallpaperItems || [];
        if (cur.length === nextList.length) {
            let same = true;
            for (let i = 0; i < cur.length; i++) {
                if (!cur[i] || cur[i].path !== nextList[i].path || cur[i].thumb !== nextList[i].thumb) {
                    same = false;
                    break;
                }
            }
            if (same) {
                if (root.selectedWallpaper === "" && nextList.length > 0) {
                    root.selectedWallpaper = root.currentWallpaper || String(nextList[0].path || "");
                }
                return;
            }
        }
        root.wallpaperItems = nextList;
        if (root.selectedWallpaper === "" && nextList.length > 0) {
            root.selectedWallpaper = root.currentWallpaper || String(nextList[0].path || "");
        }
    }

    FileView {
        id: wallIndexFile
        path: root.homeDir + "/.cache/wallpaper-thumbs/index.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const o = JSON.parse(wallIndexFile.text() || "{}");
                if (typeof o.current_wallpaper === "string" && o.current_wallpaper) {
                    root.currentWallpaper = o.current_wallpaper;
                    if (root.selectedWallpaper === "") root.selectedWallpaper = o.current_wallpaper;
                }
                if (Array.isArray(o.items)) {
                    const m = {};
                    const parsed = [];
                    for (let i = 0; i < o.items.length; i++) {
                        const it = o.items[i];
                        if (!it || !it.path) continue;
                        const name = String(it.path).split("/").pop() || "wallpaper";
                        const entry = { path: String(it.path), thumb: String(it.thumb || it.path), name: name };
                        m[entry.path] = entry;
                        parsed.push(entry);
                    }
                    root._indexedWallMap = m;
                    if (parsed.length > 0) root._updateWallpaperItems(parsed);
                }
            } catch (e) {}
        }
    }
    FileView {
        id: curWallPathFile
        path: root.homeDir + "/.config/current-theme/wallpaper.path"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const p = curWallPathFile.text().trim();
            if (p) {
                root.currentWallpaper = p;
                if (root.selectedWallpaper === "") root.selectedWallpaper = p;
            }
        }
    }
    Process {
        id: wallDirScanProc
        command: [
            "sh", "-c",
            "find \"$HOME/Pictures/wallpaper\" -maxdepth 2 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) 2>/dev/null | sort"
        ]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const lines = this.text.split("\n");
                const merged = [];
                const seen = {};
                for (let i = 0; i < lines.length; i++) {
                    const p = lines[i].trim();
                    if (!p || seen[p]) continue;
                    seen[p] = true;
                    const cached = root._indexedWallMap[p];
                    const name = p.split("/").pop() || "wallpaper";
                    merged.push({
                        path: p,
                        thumb: cached && cached.thumb ? cached.thumb : p,
                        name: name
                    });
                }
                if (merged.length > 0) {
                    root._updateWallpaperItems(merged);
                }
            }
        }
    }
    function refreshWallpapers() {
        wallIndexFile.reload();
        curWallPathFile.reload();
        if (!wallDirScanProc.running) wallDirScanProc.running = true;
    }
    function setWallpaper(wallPath) {
        const p = String(wallPath || "").trim();
        if (!p) return;
        root.currentWallpaper = p;
        root.selectedWallpaper = p;
        root.wallpaperApplyCount += 1;
        Quickshell.execDetached([
            "sh", "-c",
            root._safePathCmd + "omarchy-wallpaper set \"$1\"",
            "--", p
        ]);
    }
    function randomWallpaper() {
        _runBin("omarchy-wallpaper random");
    }

    // 13. Theme Palettes (/etc/nixos/config/omarchy/palettes.json + dynamic) & Unicolor Glass Icons
    property var themePalettes: []
    property string activeThemeSlug: "tokyo-night"
    property string selectedThemeSlug: "tokyo-night"
    property int themeApplyCount: 0
    property string iconVariant: "blue"

    readonly property var _canonicalThemes: [
        "tokyo-night", "catppuccin", "catppuccin-latte", "rose-pine", "rose-pine-moon",
        "gruvbox", "everforest", "nord", "kanagawa", "matte-black", "osaka-jade",
        "ristretto", "flexoki-light", "afterglow", "anduril-bluechip", "ethereal",
        "hackerman", "jade-horse", "last-horizon", "lumon", "lupine", "miasma",
        "solitude", "starship", "vantablack", "white", "chaos-theory", "blueberry-dark"
    ]

    function _parsePalettesJson(raw) {
        if (!raw) return false;
        try {
            const obj = JSON.parse(raw);
            if (!obj || typeof obj !== "object") return false;
            const out = [{
                slug: "dynamic",
                displayName: "Dynamic (Matugen)",
                bg: "#161922",
                surface: "#222634",
                fg: "#FFFFFF",
                accent: "#7DC4E4",
                accent_alt: "#B4BEFE",
                cyan: "#BAE6FD",
                green: "#9ECE6A",
                yellow: "#E0AF68",
                red: "#F7768E",
                blue: "#7DC4E4",
                magenta: "#BB9AF7",
                orange: "#FF9E64",
                variant: "dark",
                isDynamic: true,
                dots: ["#7DC4E4", "#B4BEFE", "#BAE6FD", "#9ECE6A", "#E0AF68", "#F7768E"]
            }];
            const added = {};
            const addOne = function(k) {
                if (!obj[k] || added[k]) return;
                added[k] = true;
                const p = obj[k];
                const accent = String(p.accent || "#7aa2f7");
                const accentAlt = String(p.accent_alt || p.magenta || accent);
                const cyan = String(p.cyan || accentAlt);
                const green = String(p.green || "#9ece6a");
                const yellow = String(p.yellow || "#e0af68");
                const red = String(p.red || p.urgent || "#f7768e");
                out.push({
                    slug: k,
                    displayName: String(p.display_name || k),
                    bg: String(p.bg || "#1a1b26"),
                    surface: String(p.surface || "#24283b"),
                    fg: String(p.fg || "#c0caf5"),
                    accent: accent,
                    accent_alt: accentAlt,
                    cyan: cyan,
                    green: green,
                    yellow: yellow,
                    red: red,
                    blue: String(p.blue || accent),
                    magenta: String(p.magenta || accentAlt),
                    orange: String(p.orange || yellow),
                    variant: String(p.variant || "dark"),
                    isDynamic: false,
                    dots: [accent, accentAlt, cyan, green, yellow, red]
                });
            };
            root._canonicalThemes.forEach(addOne);
            Object.keys(obj).sort().forEach(addOne);
            root.themePalettes = out;
            return true;
        } catch (e) {
            return false;
        }
    }

    FileView {
        id: repoPalettesFile
        path: "/etc/nixos/config/omarchy/palettes.json"
        printErrors: false
        onLoaded: root._parsePalettesJson(repoPalettesFile.text())
        onLoadFailed: userPalettesFile.reload()
    }
    FileView {
        id: userPalettesFile
        path: root.homeDir + "/.config/omarchy/palettes.json"
        printErrors: false
        onLoaded: if (root.themePalettes.length === 0) root._parsePalettesJson(userPalettesFile.text())
    }
    FileView {
        id: curThemeNameFile
        path: root.homeDir + "/.config/current-theme/name"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const n = curThemeNameFile.text().trim();
            if (n) root.activeThemeSlug = (n === "matugen" ? "dynamic" : n);
        }
    }
    FileView {
        id: iconVariantFile
        path: root.homeDir + "/.local/state/omarchy/icon-variant"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const v = iconVariantFile.text().trim().toLowerCase();
            if (v.indexOf("dark") !== -1) root.iconVariant = "dark";
            else if (v.indexOf("blue") !== -1) root.iconVariant = "blue";
        }
        onLoadFailed: gtkSettingsIconProbe.reload()
    }
    FileView {
        id: gtkSettingsIconProbe
        path: root.homeDir + "/.config/gtk-3.0/settings.ini"
        printErrors: false
        onLoaded: {
            const t = gtkSettingsIconProbe.text();
            if (t.indexOf("Maxy-Mono-Dark") !== -1) root.iconVariant = "dark";
            else if (t.indexOf("Maxy-Mono-Blue") !== -1) root.iconVariant = "blue";
        }
    }

    function setThemePalette(slug) {
        const s = String(slug || "").trim();
        if (!s) return;
        root.activeThemeSlug = s;
        root.selectedThemeSlug = s;
        root.themeApplyCount += 1;
        Quickshell.execDetached([
            "sh", "-c",
            root._safePathCmd + "omarchy-theme set \"$1\"",
            "--", s
        ]);
    }
    function setIconVariant(variant) {
        const v = String(variant || "").trim().toLowerCase() === "dark" ? "dark" : "blue";
        const themeDirName = v === "dark" ? "Maxy-Mono-Dark" : "Maxy-Mono-Blue";
        root.iconVariant = v;
        Quickshell.execDetached([
            "sh", "-c",
            root._safePathCmd + "mkdir -p \"$HOME/.local/state/omarchy\"; printf '%s\\n' \"$1\" > \"$HOME/.local/state/omarchy/icon-variant\"; printf '%s\\n' \"$2\" > \"$HOME/.local/state/omarchy/icon-theme\"; if command -v maxy-icon-theme >/dev/null 2>&1; then maxy-icon-theme \"$1\"; elif command -v gsettings >/dev/null 2>&1; then gsettings set org.gnome.desktop.interface icon-theme \"$2\" >/dev/null 2>&1 || true; fi",
            "--", v, themeDirName
        ]);
        iconReindexTimer.restart();
    }
    Timer { id: iconReindexTimer; interval: 250; repeat: false; onTriggered: root.rebuildIconIndex() }

    // 14. Fast Unicolor Frosted Glass App Icon Lookup Cache (~45x faster targeted apps scan)
    property var _blueIconMap: ({})
    property var _darkIconMap: ({})
    property bool _iconIndexLoaded: false

    Process {
        id: iconIndexProc
        command: [
            "sh", "-c",
            "for th in Maxy-Mono-Blue Maxy-Mono-Dark; do " +
            "  for base in \"$HOME/.local/share/icons/$th\" \"/etc/profiles/per-user/${USER:-$(id -un)}/share/icons/$th\" \"$HOME/.nix-profile/share/icons/$th\" \"/run/current-system/sw/share/icons/$th\"; do " +
            "    [ -d \"$base\" ] || continue; " +
            "    for sub in \"128x128/apps\" \"64x64/apps\" \"apps/scalable\" \"scalable/apps\" \"apps\"; do " +
            "      [ -d \"$base/$sub\" ] || continue; " +
            "      find -L \"$base/$sub\" -maxdepth 2 -type f \\( -name '*.png' -o -name '*.svg' \\) 2>/dev/null | awk -v t=\"$th\" '{n=$0; sub(/^.*\\//,\"\",n); sub(/\\.(svg|png)$/,\"\",n); printf \"%s\\t%s\\t%s\\n\", t, n, $0}'; " +
            "    done; " +
            "  done; " +
            "done"
        ]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const blue = {}, dark = {};
                const lines = this.text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const ln = lines[i];
                    if (!ln) continue;
                    const t1 = ln.indexOf("\t");
                    if (t1 < 0) continue;
                    const t2 = ln.indexOf("\t", t1 + 1);
                    if (t2 < 0) continue;
                    const th = ln.slice(0, t1);
                    const name = ln.slice(t1 + 1, t2);
                    const full = ln.slice(t2 + 1);
                    const target = th === "Maxy-Mono-Dark" ? dark : blue;
                    const isPng = full.slice(-4).toLowerCase() === ".png";
                    const cur = target[name] || "";
                    const curIsPng = cur.slice(-4).toLowerCase() === ".png";
                    if (!cur || (isPng && !curIsPng)) {
                        target[name] = "file://" + full;
                    }
                }
                root._blueIconMap = blue;
                root._darkIconMap = dark;
                root._iconIndexLoaded = true;
            }
        }
    }
    function rebuildIconIndex() {
        if (!iconIndexProc.running) iconIndexProc.running = true;
    }
    function refreshIconIndexIfNeeded() {
        const activeMap = root.iconVariant === "dark" ? root._darkIconMap : root._blueIconMap;
        if (!root._iconIndexLoaded || Object.keys(activeMap).length === 0) {
            root.rebuildIconIndex();
        }
    }
    function resolveAppIcon(iconStr) {
        const raw = String(iconStr || "").trim();
        if (!raw) return "";
        const _dep = root._iconIndexLoaded;
        const primary = root.iconVariant === "dark" ? root._darkIconMap : root._blueIconMap;
        const secondary = root.iconVariant === "dark" ? root._blueIconMap : root._darkIconMap;
        const baseName = raw.indexOf("/") !== -1 ? raw.split("/").pop().replace(/\.(svg|png|xpm)$/i, "") : raw.replace(/\.(svg|png|xpm)$/i, "");
        if (primary[raw]) return primary[raw];
        if (primary[baseName]) return primary[baseName];
        if (secondary[raw]) return secondary[raw];
        if (secondary[baseName]) return secondary[baseName];
        if (raw.indexOf("file://") === 0) return raw;
        if (raw[0] === "/") return "file://" + raw;
        const qsPath = Quickshell.iconPath(raw, true);
        if (qsPath) return qsPath.indexOf("://") !== -1 ? qsPath : ("file://" + qsPath);
        const qsBase = baseName !== raw ? Quickshell.iconPath(baseName, true) : "";
        if (qsBase) return qsBase.indexOf("://") !== -1 ? qsBase : ("file://" + qsBase);
        return _dep ? "" : "";
    }

    // 15. General Actions, Timers & Startup (zero idle /proc wakeups when collapsed)
    function refreshIslandData(forceWifiRescan) {
        root.refreshPlayerctlFallback();
        root.refreshWallpapers();
        curThemeNameFile.reload();
        iconVariantFile.reload();
        if (root.themePalettes.length === 0) repoPalettesFile.reload();
        if (root._blMax > 0) blCurFile.reload();
        root.refreshNetNow();
        root.refreshWifiScan(Boolean(forceWifiRescan));
        root.refreshBluetoothDevices();
    }
    function refreshNetNow() {
        wirelessFile.reload();
        if (!nmRadioProc.running) nmRadioProc.running = true;
        if (!nmProc.running) nmProc.running = true;
    }
    function openControlMenu() { root.toggleSpotlight(); }
    function openThemeMenu() { root.openIsland("theme"); }
    function openWallpaperMenu() { root.openIsland("walls"); }
    function openNetworkTui() { Quickshell.execDetached(["kitty", "--class", "floating-tui", "-e", "impala"]); netPostTuiTimer.restart(); }
    function openBluetoothTui() { Quickshell.execDetached(["kitty", "--class", "floating-tui", "-e", "bluetui"]); }
    function openSystemMonitor() { Quickshell.execDetached(["kitty", "--class", "floating-btop", "-e", "btop"]); }
    function lockScreen() { _runBin("if command -v omarchy-lock-screen >/dev/null 2>&1; then omarchy-lock-screen; elif command -v omarchy-lock >/dev/null 2>&1; then omarchy-lock; else pidof hyprlock >/dev/null 2>&1 || hyprlock; fi"); }

    Timer {
        interval: 2500
        running: root.islandExpanded
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            wirelessFile.reload();
            routeFile.reload();
        }
    }
    Timer { interval: 30000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.refreshNetNow() }
    Timer { id: netPostTuiTimer; interval: 2500; repeat: false; onTriggered: root.refreshNetNow() }

    Component.onCompleted: {
        blMaxFile.reload();
        wirelessFile.reload();
        wallIndexFile.reload();
        curWallPathFile.reload();
        repoPalettesFile.reload();
        curThemeNameFile.reload();
        root.refreshIndicatorsNow();
        root.rebuildIconIndex();
        root.refreshNetNow();
        root.refreshWifiScan(false);
        root.refreshBluetoothDevices();
    }
}
