pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property string homeDir: String(Quickshell.env("HOME") || "")
    readonly property string primaryColorsPath: homeDir + "/.config/quickshell/colors.json"
    readonly property var fallbackPalette: ({
        name: "tokyo-night", display_name: "Tokyo Night", variant: "dark",
        bg: "#1a1b26", bg_alt: "#16161e", surface: "#24283b", surface_alt: "#292e42", overlay: "#414868",
        fg: "#c0caf5", fg_dim: "#a9b1d6", muted: "#565f89", border: "#3b4261", accent: "#7aa2f7",
        accent_alt: "#bb9af7", red: "#f7768e", green: "#9ece6a", yellow: "#e0af68", blue: "#7aa2f7",
        magenta: "#bb9af7", cyan: "#7dcfff", orange: "#ff9e64", urgent: "#f7768e"
    })

    property string themeName: "tokyo-night"
    property string displayName: "Tokyo Night"
    property string variant: "dark"
    property string activeSourcePath: primaryColorsPath
    readonly property bool isLight: variant === "light"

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
    property color urgent: "#f7768e"
    property color red: "#f7768e"
    property color green: "#9ece6a"
    property color yellow: "#e0af68"
    property color blue: "#7aa2f7"
    property color magenta: "#bb9af7"
    property color cyan: "#7dcfff"
    property color orange: "#ff9e64"

    // Frosted Glass Material Tokens (Qt RGBA floats — never CSS #RRGGBBAA)
    readonly property color glassBarBg: Qt.rgba(24 / 255, 26 / 255, 32 / 255, 0.68)
    readonly property color glassBarBorder: Qt.rgba(1, 1, 1, 40 / 255)
    readonly property color glassBarSheen: Qt.rgba(1, 1, 1, 0.06)
    readonly property color glassOsdBg: Qt.rgba(24 / 255, 26 / 255, 32 / 255, 0.74)
    readonly property color glassOsdBorder: Qt.rgba(1, 1, 1, 40 / 255)
    readonly property color glassSpotlightBg: Qt.rgba(26 / 255, 29 / 255, 36 / 255, 191 / 255)
    readonly property color glassSpotlightBorder: Qt.rgba(1, 1, 1, 46 / 255)
    readonly property color glassPopupBg: Qt.rgba(24 / 255, 26 / 255, 32 / 255, 0.78)
    readonly property color glassHoverFill: Qt.rgba(1, 1, 1, 0.09)
    readonly property color glassActiveFill: Qt.rgba(1, 1, 1, 0.14)
    readonly property color glassDivider: Qt.rgba(1, 1, 1, 0.12)
    readonly property color frostFg: "#F2F4F8"
    readonly property color frostFgDim: "#A6AEBC"
    readonly property color frostBlue: "#7DC4E4"

    // Dynamic Island Strict Pure-Black Tokens (#000000 at all times, zero transparency)
    readonly property color islandBg: "#000000"
    readonly property color islandHairline: "#242426"
    readonly property color islandHairlineHover: "#3A3A3E"
    readonly property color islandBorderActive: "#FFFFFF"
    readonly property color islandText: "#FFFFFF"
    readonly property color islandTextDim: "#8E8E93"
    readonly property color islandBlue: "#7DC4E4"

    // Typography & Layout Geometry
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property string uiFontFamily: "Rubik"
    readonly property int fontSize: 12
    readonly property int fontSizeSmall: 11
    readonly property int barTopMargin: 5
    readonly property int barHeight: 30
    readonly property int barOuterHeight: 38
    readonly property int barRadius: 13
    readonly property int iconSlot: 27
    readonly property int statusSlot: 22
    readonly property int iconCanvas: 16
    readonly property int iconSize: 12
    readonly property int iconFont: 13
    readonly property int edgeMargin: 10
    readonly property int cornerRadius: 13
    readonly property int colorFadeDuration: 180

    property string _lastRaw: ""
    property bool _loadedOnce: false

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    function _hex(val, fb) {
        if (typeof val !== "string") return fb || "";
        const s = val.trim();
        if (/^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(s)) return s.slice(0, 7).toLowerCase();
        return /^#[0-9a-fA-F]{3}$/.test(s) ? ("#" + s[1] + s[1] + s[2] + s[2] + s[3] + s[3]).toLowerCase() : (fb || "");
    }

    function _mix(hexA, hexB, t) {
        const a = _hex(hexA, "#000000"), b = _hex(hexB, "#000000"), r = Math.max(0, Math.min(1, t));
        const ch = function(i) {
            return Math.round(parseInt(a.slice(i, i + 2), 16) + (parseInt(b.slice(i, i + 2), 16) - parseInt(a.slice(i, i + 2), 16)) * r).toString(16).padStart(2, "0");
        };
        return "#" + ch(1) + ch(3) + ch(5);
    }

    function _isLight(hex) {
        const h = _hex(hex, "#000000");
        return (0.299 * parseInt(h.slice(1, 3), 16) + 0.587 * parseInt(h.slice(3, 5), 16) + 0.114 * parseInt(h.slice(5, 7), 16)) / 255 > 0.52;
    }

    function parseColors(rawJson, srcPath) {
        const trimmed = String(rawJson || "").trim();
        if (!trimmed) {
            if (!root._loadedOnce) parseColors(JSON.stringify(root.fallbackPalette), "fallback");
            return;
        }
        if (trimmed === root._lastRaw) return;
        let obj = null;
        try { obj = JSON.parse(trimmed); } catch (e) { return; }
        if (!obj || typeof obj !== "object") return;
        root._lastRaw = trimmed;
        root._loadedOnce = true;
        if (srcPath) root.activeSourcePath = srcPath;
        const f = root.fallbackPalette, cBg = _hex(obj.bg, f.bg), cFg = _hex(obj.fg, f.fg);
        const cSurface = _hex(obj.surface, _mix(cBg, cFg, 0.08)), cMuted = _hex(obj.muted, _mix(cBg, cFg, 0.42));
        const cAccent = _hex(obj.accent, f.accent), cAccentAlt = _hex(obj.accent_alt, cAccent), cUrgent = _hex(obj.urgent, _hex(obj.red, f.urgent));
        const detVar = (obj.variant === "light" || obj.variant === "dark") ? obj.variant : (_isLight(cBg) ? "light" : "dark");
        root.themeName = (typeof obj.name === "string" && obj.name) ? obj.name : "dynamic";
        root.displayName = (typeof obj.display_name === "string" && obj.display_name) ? obj.display_name : root.themeName;
        root.variant = detVar;
        root.bg = cBg;
        root.surface = cSurface;
        root.fg = cFg;
        root.muted = cMuted;
        root.accent = cAccent;
        root.accent_alt = cAccentAlt;
        root.urgent = cUrgent;
        root.bg_alt = _hex(obj.bg_alt, _mix(cBg, detVar === "light" ? "#ffffff" : "#000000", 0.18));
        root.surface_alt = _hex(obj.surface_alt, _mix(cSurface, cFg, 0.08));
        root.overlay = _hex(obj.overlay, _mix(cSurface, cFg, 0.18));
        root.fg_dim = _hex(obj.fg_dim, _mix(cFg, cMuted, 0.35));
        root.border = _hex(obj.border, _mix(cSurface, cMuted, 0.5));
        root.red = _hex(obj.red, cUrgent);
        root.green = _hex(obj.green, detVar === "light" ? "#40a02b" : f.green);
        root.yellow = _hex(obj.yellow, detVar === "light" ? "#df8e1d" : f.yellow);
        root.blue = _hex(obj.blue, cAccent);
        root.magenta = _hex(obj.magenta, cAccentAlt);
        root.cyan = _hex(obj.cyan, cAccentAlt);
        root.orange = _hex(obj.orange, _mix(String(root.red), String(root.yellow), 0.5));
    }

    FileView {
        id: colorsFile
        path: root.primaryColorsPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.parseColors(colorsFile.text(), root.primaryColorsPath)
        onLoadFailed: if (!root._loadedOnce) root.parseColors(JSON.stringify(root.fallbackPalette), "fallback")
    }

    IpcHandler {
        target: "theme"
        function reload(): string {
            root._lastRaw = "";
            colorsFile.reload();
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

    Component.onCompleted: colorsFile.reload()
}
