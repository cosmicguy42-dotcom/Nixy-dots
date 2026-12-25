pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string homeDir: String(Quickshell.env("HOME") || "")
    readonly property string primaryColorsPath: homeDir + "/.config/quickshell/colors.json"

    // Built-in Tokyo Night fallback palette
    readonly property var fallbackPalette: ({
        name: "tokyo-night",
        display_name: "Tokyo Night",
        variant: "dark",
        bg: "#1a1b26",
        bg_alt: "#16161e",
        surface: "#24283b",
        surface_alt: "#292e42",
        overlay: "#414868",
        fg: "#c0caf5",
        fg_dim: "#a9b1d6",
        muted: "#565f89",
        border: "#3b4261",
        accent: "#7aa2f7",
        accent_alt: "#bb9af7",
        red: "#f7768e",
        green: "#9ece6a",
        yellow: "#e0af68",
        blue: "#7aa2f7",
        magenta: "#bb9af7",
        cyan: "#7dcfff",
        orange: "#ff9e64",
        urgent: "#f7768e"
    })

    // Theme metadata
    property string themeName: "tokyo-night"
    property string displayName: "Tokyo Night"
    property string variant: "dark"
    property string activeSourcePath: ""
    readonly property bool isLight: variant === "light"

    // Core 7 + extended live color tokens
    property color bg: "#1a1b26"
    property color bg_alt: "#16161e"
    property color surface: "#24283b"
    property color surface_alt: "#292e42"
    property color overlay: "#414868"
    property color fg: "#c0caf5"
    property color fg_dim: "#a9b1d6"
    property color muted: "#565f89"
    property color border: "#3b4261"
    property color accent: "#7aa2f7"
    property color accent_alt: "#bb9af7"
    property color red: "#f7768e"
    property color green: "#9ece6a"
    property color yellow: "#e0af68"
    property color blue: "#7aa2f7"
    property color magenta: "#bb9af7"
    property color cyan: "#7dcfff"
    property color orange: "#ff9e64"
    property color urgent: "#f7768e"

    // Typography & bar geometry tokens
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 12
    readonly property int fontSizeSmall: 11
    readonly property int barHeight: 26
    readonly property int iconSlot: 27       // 12px icon + 7.5px margin each side = 27px
    readonly property int iconCanvas: 16
    readonly property int iconSize: 12
    readonly property int iconFont: 13
    readonly property int statusSlot: 21
    readonly property int edgeMargin: 8
    readonly property int cornerRadius: 0
    readonly property int colorFadeDuration: 180

    property string _lastRaw: ""
    property bool _loadedOnce: false
    property bool _reloadQueued: false

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    function _normalizeHex(val) {
        if (typeof val !== "string") return "";
        const s = val.trim();
        if (/^#[0-9a-fA-F]{6}$/.test(s)) return s.toLowerCase();
        if (/^#[0-9a-fA-F]{8}$/.test(s)) return s.slice(0, 7).toLowerCase();
        if (/^#[0-9a-fA-F]{3}$/.test(s)) {
            return ("#" + s[1] + s[1] + s[2] + s[2] + s[3] + s[3]).toLowerCase();
        }
        return "";
    }

    function _validColor(val, fallbackHex) {
        const norm = _normalizeHex(val);
        return norm !== "" ? norm : fallbackHex;
    }

    function _hexToRgb(hex) {
        const h = _normalizeHex(hex) || "#000000";
        return {
            r: parseInt(h.slice(1, 3), 16),
            g: parseInt(h.slice(3, 5), 16),
            b: parseInt(h.slice(5, 7), 16)
        };
    }

    function _mixHex(hexA, hexB, ratio) {
        const a = _hexToRgb(hexA);
        const b = _hexToRgb(hexB);
        const t = Math.max(0, Math.min(1, ratio));
        const r = Math.round(a.r + (b.r - a.r) * t).toString(16).padStart(2, "0");
        const g = Math.round(a.g + (b.g - a.g) * t).toString(16).padStart(2, "0");
        const bl = Math.round(a.b + (b.b - a.b) * t).toString(16).padStart(2, "0");
        return "#" + r + g + bl;
    }

    function _isLightHex(hex) {
        const c = _hexToRgb(hex);
        const lum = (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) / 255;
        return lum > 0.52;
    }

    function applyFallback() {
        const f = root.fallbackPalette;
        root.themeName = f.name;
        root.displayName = f.display_name;
        root.variant = f.variant;
        root.bg = f.bg;
        root.bg_alt = f.bg_alt;
        root.surface = f.surface;
        root.surface_alt = f.surface_alt;
        root.overlay = f.overlay;
        root.fg = f.fg;
        root.fg_dim = f.fg_dim;
        root.muted = f.muted;
        root.border = f.border;
        root.accent = f.accent;
        root.accent_alt = f.accent_alt;
        root.red = f.red;
        root.green = f.green;
        root.yellow = f.yellow;
        root.blue = f.blue;
        root.magenta = f.magenta;
        root.cyan = f.cyan;
        root.orange = f.orange;
        root.urgent = f.urgent;
    }

    function parseColors(rawJson, srcPath) {
        if (!rawJson || typeof rawJson !== "string") return;
        const trimmed = rawJson.trim();
        if (trimmed.length === 0) {
            if (!root._loadedOnce) root.applyFallback();
            return;
        }
        if (trimmed === root._lastRaw) {
            if (srcPath && root.activeSourcePath !== srcPath) {
                root.activeSourcePath = srcPath;
            }
            return;
        }

        let obj = null;
        try {
            obj = JSON.parse(trimmed);
        } catch (e) {
            return;
        }
        if (!obj || typeof obj !== "object") return;

        root._lastRaw = trimmed;
        root._loadedOnce = true;
        if (srcPath) root.activeSourcePath = srcPath;

        const f = root.fallbackPalette;

        // 1. Resolve the 7 core contract keys first
        const cBg = _validColor(obj.bg, f.bg);
        const cFg = _validColor(obj.fg, f.fg);
        const cSurface = _validColor(obj.surface, _mixHex(cBg, cFg, 0.08));
        const cMuted = _validColor(obj.muted, _mixHex(cBg, cFg, 0.42));
        const cAccent = _validColor(obj.accent, f.accent);
        const cAccentAlt = _validColor(obj.accent_alt, cAccent);
        const cUrgent = _validColor(obj.urgent, _validColor(obj.red, f.urgent));

        const detectedVariant = (obj.variant === "light" || obj.variant === "dark")
            ? obj.variant
            : (_isLightHex(cBg) ? "light" : "dark");

        root.themeName = (typeof obj.name === "string" && obj.name.length > 0) ? obj.name : "dynamic";
        root.displayName = (typeof obj.display_name === "string" && obj.display_name.length > 0) ? obj.display_name : root.themeName;
        root.variant = detectedVariant;

        // 2. Assign core 7 + derived extended keys so both 7-key and 24-key JSON work 100% cleanly
        root.bg = cBg;
        root.surface = cSurface;
        root.fg = cFg;
        root.muted = cMuted;
        root.accent = cAccent;
        root.accent_alt = cAccentAlt;
        root.urgent = cUrgent;

        root.bg_alt = _validColor(obj.bg_alt, _mixHex(cBg, detectedVariant === "light" ? "#ffffff" : "#000000", 0.18));
        root.surface_alt = _validColor(obj.surface_alt, _mixHex(cSurface, cFg, 0.08));
        root.overlay = _validColor(obj.overlay, _mixHex(cSurface, cFg, 0.18));
        root.fg_dim = _validColor(obj.fg_dim, _mixHex(cFg, cMuted, 0.35));
        root.border = _validColor(obj.border, _mixHex(cSurface, cMuted, 0.5));
        root.red = _validColor(obj.red, cUrgent);
        root.green = _validColor(obj.green, detectedVariant === "light" ? "#40a02b" : f.green);
        root.yellow = _validColor(obj.yellow, detectedVariant === "light" ? "#df8e1d" : f.yellow);
        root.blue = _validColor(obj.blue, cAccent);
        root.magenta = _validColor(obj.magenta, cAccentAlt);
        root.cyan = _validColor(obj.cyan, cAccentAlt);
        root.orange = _validColor(obj.orange, _mixHex(root.red, root.yellow, 0.5));
    }

    function parsePayload(payload) {
        if (!payload || typeof payload !== "string") return;
        const sepIdx = payload.indexOf("\n");
        if (payload.indexOf("SOURCE=") === 0 && sepIdx !== -1) {
            const srcPath = payload.slice(7, sepIdx).trim();
            const rawJson = payload.slice(sepIdx + 1);
            root.parseColors(rawJson, srcPath);
        } else {
            root.parseColors(payload, root.primaryColorsPath);
        }
    }

    function reloadFromDisk() {
        if (themeReaderProc.running) {
            root._reloadQueued = true;
            return;
        }
        themeReaderProc.running = true;
    }

    // Primary live watcher on ~/.config/quickshell/colors.json with watchChanges: true
    FileView {
        id: colorsFile
        path: root.primaryColorsPath
        watchChanges: true
        printErrors: false

        onFileChanged: reload()
        onLoaded: root.parseColors(colorsFile.text(), root.primaryColorsPath)
        onLoadFailed: function(err) {
            root.reloadFromDisk();
        }
    }

    // Multi-path VFS fallback reader (handles ~/.cache/theme/colors.json, ~/.config/omarchy/current/colors.json, or mv swaps)
    Process {
        id: themeReaderProc
        command: [
            "sh", "-c",
            "best=''; " +
            "for f in \"$HOME/.config/quickshell/colors.json\" \"$HOME/.cache/theme/colors.json\" \"$HOME/.config/omarchy/current/colors.json\" \"$HOME/.config/current-theme/colors.json\"; do " +
            "  [ -s \"$f\" ] || continue; " +
            "  if [ -z \"$best\" ] || [ \"$f\" -nt \"$best\" ]; then best=\"$f\"; fi; " +
            "done; " +
            "if [ -n \"$best\" ]; then printf 'SOURCE=%s\\n' \"$best\"; cat \"$best\"; fi"
        ]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                root.parsePayload(this.text);
            }
        }
        onExited: function(code, status) {
            if (root._reloadQueued) {
                root._reloadQueued = false;
                themeReaderProc.running = true;
            } else if (!root._loadedOnce && code !== 0) {
                root.applyFallback();
            }
        }
    }

    // IPC endpoint: `quickshell ipc -p "$HOME/.config/quickshell" call theme reload`
    IpcHandler {
        target: "theme"

        function reload(): string {
            root._lastRaw = "";
            colorsFile.reload();
            root.reloadFromDisk();
            return "reloading";
        }

        function status(): string {
            return JSON.stringify({
                name: root.themeName,
                display_name: root.displayName,
                variant: root.variant,
                bg: String(root.bg),
                surface: String(root.surface),
                fg: String(root.fg),
                muted: String(root.muted),
                accent: String(root.accent),
                accent_alt: String(root.accent_alt),
                urgent: String(root.urgent),
                source: root.activeSourcePath
            });
        }
    }

    // Gentle fallback check if a writer unlinks/replaces colors.json or updates ~/.cache/theme/colors.json
    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: root.reloadFromDisk()
    }

    Component.onCompleted: {
        colorsFile.reload();
        root.reloadFromDisk();
    }
}
