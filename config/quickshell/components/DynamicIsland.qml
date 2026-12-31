pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import ".."

// qmllint disable uncreatable-type
PanelWindow {
    id: root

    readonly property string currentMode: {
        const m = String(Services.islandMode || "resting");
        if (m === "sound" || m === "walls" || m === "theme" || m === "network" || m === "wifi" || m === "bt" || m === "hub") {
            return m;
        }
        return "resting";
    }
    readonly property bool expanded: root.currentMode !== "resting"
    readonly property bool isCompactNet: root.currentMode === "network" || root.currentMode === "wifi" || root.currentMode === "bt"
    readonly property bool isPrimaryScreen: Quickshell.screens.length === 0 || root.screen === Quickshell.screens[0]

    // Always visible by default (Services.islandVisible, never gated by legacy bar-off)
    visible: Services.islandVisible || root.expanded
    color: "transparent"

    WlrLayershell.namespace: "maxy-island"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: (root.expanded && root.isPrimaryScreen) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    anchors { top: true; bottom: true; left: true; right: true }

    Region { id: restingMask; item: islandCapsule; radius: Math.round(islandCapsule.radius) }
    Region { id: expandedMask; item: dismissBackdrop }
    mask: root.expanded ? expandedMask : restingMask

    readonly property bool hasCompactBanner: (root.compactNetSubmode === "bt" && Services.btStatusMessage !== "")
        || (root.compactNetSubmode === "wifi" && Services.wifiPasswordSsid !== "")

    // Exact target geometry per mode (100% pure solid #000000 capsule)
    readonly property int targetWidth: {
        if (root.currentMode === "resting") return Services.cavaActive ? 158 : 96;
        if (root.currentMode === "sound") return 360;
        if (root.currentMode === "walls") return 540;
        if (root.currentMode === "theme") return 430;
        if (root.isCompactNet) return 380;
        return 436; // "hub" — Android Material You Quick Settings width
    }
    readonly property int targetHeight: {
        if (root.currentMode === "resting") return 30;
        if (root.currentMode === "sound") return 156;
        if (root.currentMode === "walls") return 210;
        if (root.currentMode === "theme") return 276;
        if (root.isCompactNet) return root.hasCompactBanner ? 310 : 268;
        return 408; // "hub" — Android Material You Quick Settings height
    }
    readonly property int targetRadius: {
        if (root.currentMode === "resting") return 15;
        if (root.currentMode === "hub") return 28;
        return 22;
    }

    // Internal UI navigation & selection state
    property string hubActiveTab: "control"
    property string compactNetSubmode: "wifi"
    property int wallsSelectedIndex: 0
    property string themeSearchQuery: ""
    property int themeSelectedIndex: 0
    property int netSelectedIndex: 0

    readonly property var filteredThemes: {
        const all = Services.themePalettes || [];
        const q = root.themeSearchQuery.trim().toLowerCase();
        if (q === "") return all;
        const out = [];
        for (let i = 0; i < all.length; i++) {
            const it = all[i];
            if (!it) continue;
            const dn = String(it.displayName || "").toLowerCase();
            const sl = String(it.slug || "").toLowerCase();
            if (dn.indexOf(q) !== -1 || sl.indexOf(q) !== -1) {
                out.push(it);
            }
        }
        return out;
    }

    function toFileUrl(rawPath: string): string {
        const s = String(rawPath || "").trim();
        if (s === "") return "";
        if (s.indexOf("file://") === 0 || s.indexOf("http://") === 0 || s.indexOf("https://") === 0) {
            return s;
        }
        return "file://" + s;
    }

    function themeDotsFor(item: var): var {
        if (!item) return ["#7DC4E4", "#FFFFFF", "#8E8E93", "#3A3A3E"];
        if (item.dots && item.dots.length >= 4) return item.dots;
        const out = [];
        const candidates = [
            item.accent,
            item.cyan,
            item.magenta || item.accent_alt,
            item.green,
            item.red || item.yellow,
            item.fg
        ];
        for (let i = 0; i < candidates.length && out.length < 6; i++) {
            const c = String(candidates[i] || "").trim();
            if (c !== "" && out.indexOf(c) === -1) out.push(c);
        }
        while (out.length < 4) out.push("#8E8E93");
        return out;
    }

    function setPipewireVolume(pct: int) {
        Services.setVolume(pct);
    }

    function switchAudioOutput() {
        Services.switchAudioSink();
    }

    function setDisplayBrightness(pct: int) {
        Services.setBrightness(pct);
    }

    readonly property string selectedWallpaperPath: {
        const items = Services.wallpaperItems || [];
        if (root.wallsSelectedIndex >= 0 && root.wallsSelectedIndex < items.length && items[root.wallsSelectedIndex]) {
            return String(items[root.wallsSelectedIndex].path || "");
        }
        return "";
    }

    function syncSelectedWallPreview() {
        Services.selectedWallpaper = root.selectedWallpaperPath;
    }

    function positionWallViews(idx: int) {
        if (wallsFilmstrip.count > 0 && idx >= 0 && idx < wallsFilmstrip.count) {
            wallsFilmstrip.positionViewAtIndex(idx, ListView.Center);
        }
        if (hubWallGrid.count > 0 && idx >= 0 && idx < hubWallGrid.count) {
            hubWallGrid.positionViewAtIndex(idx, GridView.Contain);
        }
    }

    function selectWallIndex(idx: int) {
        const items = Services.wallpaperItems || [];
        if (items.length === 0) {
            root.wallsSelectedIndex = 0;
            root.syncSelectedWallPreview();
            return;
        }
        const clamped = Math.max(0, Math.min(items.length - 1, idx));
        root.wallsSelectedIndex = clamped;
        root.syncSelectedWallPreview();
        root.positionWallViews(clamped);
    }

    function syncWallpaperIndex() {
        const items = Services.wallpaperItems || [];
        if (items.length === 0) {
            root.wallsSelectedIndex = 0;
            root.syncSelectedWallPreview();
            return;
        }
        const cur = String(Services.currentWallpaper || "");
        let found = 0;
        for (let i = 0; i < items.length; i++) {
            if (items[i] && String(items[i].path || "") === cur) {
                found = i;
                break;
            }
        }
        root.wallsSelectedIndex = found;
        root.syncSelectedWallPreview();
        root.positionWallViews(found);
        wallsCenterTimer.restart();
    }

    function openHubWallsTab() {
        root.hubActiveTab = "walls";
        Services.refreshWallpapers();
        root.syncWallpaperIndex();
        root.clearThemeInputFocus();
        focusDelay.restart();
    }

    onHubActiveTabChanged: {
        if (root.currentMode === "hub") {
            Services.islandTab = root.hubActiveTab;
        }
    }

    function clearThemeInputFocus() {
        themeSearchInput.focus = false;
        hubThemeSearchInput.focus = false;
        compactWifiPassInput.focus = false;
        hubWifiPassInput.focus = false;
        islandFocusScope.forceActiveFocus();
    }

    function resetThemeSearchAndSync() {
        root.themeSearchQuery = "";
        themeSearchInput.text = "";
        hubThemeSearchInput.text = "";
        root.syncThemeIndex();
    }

    function syncSelectedThemePreview() {
        const items = root.filteredThemes || [];
        if (root.themeSelectedIndex >= 0 && root.themeSelectedIndex < items.length && items[root.themeSelectedIndex]) {
            Services.selectedThemeSlug = String(items[root.themeSelectedIndex].slug || "");
        } else {
            Services.selectedThemeSlug = "";
        }
    }

    function syncThemeIndex() {
        const items = root.filteredThemes || [];
        if (items.length === 0) {
            root.themeSelectedIndex = 0;
            root.syncSelectedThemePreview();
            return;
        }
        const cur = String(Services.activeThemeSlug || Theme.themeName || "");
        let found = 0;
        for (let i = 0; i < items.length; i++) {
            if (items[i] && String(items[i].slug || "") === cur) {
                found = i;
                break;
            }
        }
        root.themeSelectedIndex = found;
        root.syncSelectedThemePreview();
        compactThemeList.positionViewAtIndex(found, ListView.Contain);
        hubThemeList.positionViewAtIndex(found, ListView.Contain);
    }

    // Strict Enter-only wallpaper browsing: navigation, wheel, thumbnail clicks & Random NEVER auto-apply!
    function stepWallSelection(delta: int) {
        const items = Services.wallpaperItems || [];
        const len = items.length;
        if (len === 0) return;
        const nxt = ((root.wallsSelectedIndex + delta) % len + len) % len;
        root.selectWallIndex(nxt);
    }

    function selectRandomWallPreview() {
        const items = Services.wallpaperItems || [];
        const len = items.length;
        if (len === 0) return;
        let idx = 0;
        if (len > 1) {
            idx = Math.floor(Math.random() * (len - 1));
            if (idx >= root.wallsSelectedIndex) idx += 1;
        }
        root.selectWallIndex(idx);
        root.clearThemeInputFocus();
    }

    function applySelectedWallNow() {
        const p = root.selectedWallpaperPath;
        if (p !== "") Services.setWallpaper(p);
    }

    // Enter-only theme browsing: moving selection NEVER auto-applies a theme!
    function stepThemeSelection(delta: int, listRef: ListView) {
        const items = root.filteredThemes || [];
        if (items.length === 0) return;
        const nxt = Math.max(0, Math.min(items.length - 1, root.themeSelectedIndex + delta));
        root.themeSelectedIndex = nxt;
        root.syncSelectedThemePreview();
        if (listRef) listRef.positionViewAtIndex(nxt, ListView.Contain);
    }

    function applySelectedThemeNow() {
        const items = root.filteredThemes || [];
        if (root.themeSelectedIndex >= 0 && root.themeSelectedIndex < items.length) {
            const it = items[root.themeSelectedIndex];
            if (it && it.slug) Services.setThemePalette(String(it.slug));
        }
    }

    Timer {
        id: wallsCenterTimer
        interval: 30
        repeat: false
        onTriggered: root.positionWallViews(root.wallsSelectedIndex)
    }

    Timer {
        id: focusDelay
        interval: 25
        repeat: false
        onTriggered: {
            if (!root.expanded) return;
            if (root.currentMode === "theme") {
                hubThemeSearchInput.focus = false;
                if (root.themeSearchQuery === "" && themeSearchInput.text !== "") {
                    themeSearchInput.text = "";
                }
                themeSearchInput.forceActiveFocus();
            } else if (root.currentMode === "hub" && root.hubActiveTab === "theme") {
                themeSearchInput.focus = false;
                if (root.themeSearchQuery === "" && hubThemeSearchInput.text !== "") {
                    hubThemeSearchInput.text = "";
                }
                hubThemeSearchInput.forceActiveFocus();
            } else {
                root.clearThemeInputFocus();
            }
        }
    }

    onCurrentModeChanged: {
        root.clearThemeInputFocus();
        if (root.currentMode === "resting") return;

        if (root.currentMode === "walls") {
            Services.refreshWallpapers();
            root.syncWallpaperIndex();
        } else if (root.currentMode === "theme") {
            root.resetThemeSearchAndSync();
        } else if (root.currentMode === "bt") {
            root.compactNetSubmode = "bt";
            root.netSelectedIndex = 0;
            Services.refreshBluetoothDevices();
        } else if (root.currentMode === "network" || root.currentMode === "wifi") {
            root.compactNetSubmode = "wifi";
            root.netSelectedIndex = 0;
            Services.refreshWifiScan(false);
        } else if (root.currentMode === "hub") {
            root.hubActiveTab = "control";
            Services.islandTab = "control";
            root.themeSearchQuery = "";
            themeSearchInput.text = "";
            hubThemeSearchInput.text = "";
            Services.refreshBluetoothDevices();
        }
        focusDelay.restart();
    }

    Connections {
        target: Services
        function onWallpaperItemsChanged() {
            if (root.currentMode === "walls" || (root.currentMode === "hub" && root.hubActiveTab === "walls")) {
                const items = Services.wallpaperItems || [];
                const targetPath = String(Services.selectedWallpaper || Services.currentWallpaper || "");
                if (targetPath !== "" && items.length > 0) {
                    for (let i = 0; i < items.length; i++) {
                        if (items[i] && String(items[i].path || "") === targetPath) {
                            root.selectWallIndex(i);
                            return;
                        }
                    }
                }
                root.syncWallpaperIndex();
            }
        }
        function onThemePalettesChanged() {
            if (root.currentMode === "theme" || (root.currentMode === "hub" && root.hubActiveTab === "theme")) {
                root.syncThemeIndex();
            }
        }
        function onWifiPasswordSsidChanged() {
            if (Services.wifiPasswordSsid === "") return;
            if (root.isCompactNet && root.compactNetSubmode === "wifi") {
                compactWifiPassInput.text = "";
                compactWifiPassInput.forceActiveFocus();
            } else if (root.currentMode === "hub" && root.hubActiveTab === "wifi") {
                hubWifiPassInput.text = "";
                hubWifiPassInput.forceActiveFocus();
            }
        }
    }

    FocusScope {
        id: islandFocusScope
        anchors.fill: parent
        focus: true

        Keys.onPressed: function(e) {
            if (!root.expanded) return;

            if (e.key === Qt.Key_Escape) {
                e.accepted = true;
                Services.closeIsland();
                return;
            }

            if (root.currentMode === "sound") {
                if (e.key === Qt.Key_Space || e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_K) {
                    e.accepted = true; Services.mediaToggle();
                } else if (e.key === Qt.Key_Left) {
                    e.accepted = true; root.setPipewireVolume(Services.volumePercent - 4);
                } else if (e.key === Qt.Key_Right) {
                    e.accepted = true; root.setPipewireVolume(Services.volumePercent + 4);
                } else if (e.key === Qt.Key_P || e.key === Qt.Key_BracketLeft) {
                    e.accepted = true; Services.mediaPrev();
                } else if (e.key === Qt.Key_N || e.key === Qt.Key_BracketRight) {
                    e.accepted = true; Services.mediaNext();
                } else if (e.key === Qt.Key_M) {
                    e.accepted = true; Services.toggleMute();
                } else if (e.key === Qt.Key_O || e.key === Qt.Key_S) {
                    e.accepted = true; root.switchAudioOutput();
                } else if (e.key === Qt.Key_Tab || e.key === Qt.Key_H) {
                    e.accepted = true; Services.openIsland("hub");
                }
            } else if (root.currentMode === "walls") {
                if (e.key === Qt.Key_Left || e.key === Qt.Key_H || e.key === Qt.Key_Up || e.key === Qt.Key_K) {
                    e.accepted = true; root.stepWallSelection(-1);
                } else if (e.key === Qt.Key_Right || e.key === Qt.Key_L || e.key === Qt.Key_Down || e.key === Qt.Key_J) {
                    e.accepted = true; root.stepWallSelection(1);
                } else if (e.key === Qt.Key_PageUp) {
                    e.accepted = true; root.stepWallSelection(-4);
                } else if (e.key === Qt.Key_PageDown) {
                    e.accepted = true; root.stepWallSelection(4);
                } else if (e.key === Qt.Key_Home) {
                    e.accepted = true; root.selectWallIndex(0);
                } else if (e.key === Qt.Key_End) {
                    e.accepted = true; root.selectWallIndex(Math.max(0, Services.wallpaperItems.length - 1));
                } else if (e.key === Qt.Key_R) {
                    e.accepted = true; root.selectRandomWallPreview();
                } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                    e.accepted = true; root.applySelectedWallNow();
                } else if (e.key === Qt.Key_Tab) {
                    e.accepted = true; Services.openIsland("hub");
                }
            } else if (root.currentMode === "theme") {
                if (e.key === Qt.Key_Up) {
                    e.accepted = true; root.stepThemeSelection(-1, compactThemeList);
                } else if (e.key === Qt.Key_Down) {
                    e.accepted = true; root.stepThemeSelection(1, compactThemeList);
                } else if (e.key === Qt.Key_PageUp) {
                    e.accepted = true; root.stepThemeSelection(-5, compactThemeList);
                } else if (e.key === Qt.Key_PageDown) {
                    e.accepted = true; root.stepThemeSelection(5, compactThemeList);
                } else if (e.key === Qt.Key_Home) {
                    e.accepted = true; root.stepThemeSelection(-9999, compactThemeList);
                } else if (e.key === Qt.Key_End) {
                    e.accepted = true; root.stepThemeSelection(9999, compactThemeList);
                } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                    e.accepted = true; root.applySelectedThemeNow();
                } else if (e.key === Qt.Key_Tab) {
                    e.accepted = true;
                    Services.setIconVariant(Services.iconVariant === "blue" ? "dark" : "blue");
                }
            } else if (root.isCompactNet) {
                if (compactWifiPassInput.activeFocus) return;
                if (e.key === Qt.Key_Tab || e.key === Qt.Key_Left || e.key === Qt.Key_Right) {
                    e.accepted = true;
                    root.compactNetSubmode = (root.compactNetSubmode === "wifi") ? "bt" : "wifi";
                    root.netSelectedIndex = 0;
                    if (root.compactNetSubmode === "wifi") Services.refreshWifiScan(false);
                    else Services.refreshBluetoothDevices();
                } else if (e.key === Qt.Key_Up) {
                    e.accepted = true;
                    const maxU = (root.compactNetSubmode === "wifi" ? Services.wifiNetworks.length : Services.btDevices.length) - 1;
                    root.netSelectedIndex = Math.max(0, Math.min(Math.max(0, maxU), root.netSelectedIndex - 1));
                    if (root.compactNetSubmode === "wifi") compactWifiList.positionViewAtIndex(root.netSelectedIndex, ListView.Contain);
                    else compactBtList.positionViewAtIndex(root.netSelectedIndex, ListView.Contain);
                } else if (e.key === Qt.Key_Down) {
                    e.accepted = true;
                    const maxD = (root.compactNetSubmode === "wifi" ? Services.wifiNetworks.length : Services.btDevices.length) - 1;
                    root.netSelectedIndex = Math.max(0, Math.min(Math.max(0, maxD), root.netSelectedIndex + 1));
                    if (root.compactNetSubmode === "wifi") compactWifiList.positionViewAtIndex(root.netSelectedIndex, ListView.Contain);
                    else compactBtList.positionViewAtIndex(root.netSelectedIndex, ListView.Contain);
                } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                    e.accepted = true;
                    if (root.compactNetSubmode === "wifi") {
                        const nets = Services.wifiNetworks || [];
                        if (root.netSelectedIndex >= 0 && root.netSelectedIndex < nets.length && !nets[root.netSelectedIndex].inUse) {
                            Services.connectWifi(String(nets[root.netSelectedIndex].ssid || ""), "");
                        }
                    } else {
                        const devs = Services.btDevices || [];
                        if (root.netSelectedIndex >= 0 && root.netSelectedIndex < devs.length) {
                            Services.btToggleDevice(devs[root.netSelectedIndex]);
                        }
                    }
                } else if (e.key === Qt.Key_Delete && root.compactNetSubmode === "bt") {
                    const fDevs = Services.btDevices || [];
                    if (root.netSelectedIndex >= 0 && root.netSelectedIndex < fDevs.length && fDevs[root.netSelectedIndex].paired) {
                        e.accepted = true;
                        Services.btForget(String(fDevs[root.netSelectedIndex].mac || ""));
                    }
                } else if (e.key === Qt.Key_R) {
                    e.accepted = true;
                    if (root.compactNetSubmode === "wifi") Services.refreshWifiScan(true);
                    else Services.btToggleScan();
                }
            } else if (root.currentMode === "hub") {
                if (!hubThemeSearchInput.activeFocus && !hubWifiPassInput.activeFocus) {
                    if (e.key === Qt.Key_1 || (e.key === Qt.Key_Backspace && root.hubActiveTab !== "control")) {
                        e.accepted = true;
                        root.hubActiveTab = "control";
                        root.clearThemeInputFocus();
                    }
                    else if (e.key === Qt.Key_2) { e.accepted = true; root.openHubWallsTab(); }
                    else if (e.key === Qt.Key_3) { e.accepted = true; root.hubActiveTab = "theme"; root.resetThemeSearchAndSync(); focusDelay.restart(); }
                    else if (e.key === Qt.Key_4) { e.accepted = true; root.hubActiveTab = "wifi"; root.clearThemeInputFocus(); Services.refreshWifiScan(false); }
                    else if (e.key === Qt.Key_5) { e.accepted = true; root.hubActiveTab = "bt"; root.clearThemeInputFocus(); Services.refreshBluetoothDevices(); }
                    else if (root.hubActiveTab === "control" && e.key === Qt.Key_Space) { e.accepted = true; Services.mediaToggle(); }
                    else if (root.hubActiveTab === "bt" && e.key === Qt.Key_R) { e.accepted = true; Services.btToggleScan(); }
                    else if (root.hubActiveTab === "wifi" && e.key === Qt.Key_R) { e.accepted = true; Services.refreshWifiScan(true); }
                }
                if (root.hubActiveTab === "walls") {
                    if (e.key === Qt.Key_Left || e.key === Qt.Key_H) { e.accepted = true; root.stepWallSelection(-1); }
                    else if (e.key === Qt.Key_Right || e.key === Qt.Key_L) { e.accepted = true; root.stepWallSelection(1); }
                    else if (e.key === Qt.Key_Up || e.key === Qt.Key_K) { e.accepted = true; root.stepWallSelection(-3); }
                    else if (e.key === Qt.Key_Down || e.key === Qt.Key_J) { e.accepted = true; root.stepWallSelection(3); }
                    else if (e.key === Qt.Key_PageUp) { e.accepted = true; root.stepWallSelection(-9); }
                    else if (e.key === Qt.Key_PageDown) { e.accepted = true; root.stepWallSelection(9); }
                    else if (e.key === Qt.Key_Home) { e.accepted = true; root.selectWallIndex(0); }
                    else if (e.key === Qt.Key_End) { e.accepted = true; root.selectWallIndex(Math.max(0, Services.wallpaperItems.length - 1)); }
                    else if (e.key === Qt.Key_R) { e.accepted = true; root.selectRandomWallPreview(); }
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { e.accepted = true; root.applySelectedWallNow(); }
                } else if (root.hubActiveTab === "theme") {
                    if (e.key === Qt.Key_Up) { e.accepted = true; root.stepThemeSelection(-1, hubThemeList); }
                    else if (e.key === Qt.Key_Down) { e.accepted = true; root.stepThemeSelection(1, hubThemeList); }
                    else if (e.key === Qt.Key_PageUp) { e.accepted = true; root.stepThemeSelection(-5, hubThemeList); }
                    else if (e.key === Qt.Key_PageDown) { e.accepted = true; root.stepThemeSelection(5, hubThemeList); }
                    else if (e.key === Qt.Key_Home) { e.accepted = true; root.stepThemeSelection(-9999, hubThemeList); }
                    else if (e.key === Qt.Key_End) { e.accepted = true; root.stepThemeSelection(9999, hubThemeList); }
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { e.accepted = true; root.applySelectedThemeNow(); }
                }
            }
        }

        // Full-screen transparent click-outside backdrop when expanded
        Item {
            id: dismissBackdrop
            anchors.fill: parent
            MouseArea {
                anchors.fill: parent
                enabled: root.expanded
                acceptedButtons: Qt.AllButtons
                onPressed: function(m) {
                    m.accepted = true;
                    Services.closeIsland();
                }
            }
        }

        // ======================================================================
        // STRICT #000000 SOLID BLACK DYNAMIC ISLAND CAPSULE (opacity: 1.0 ALWAYS)
        // ======================================================================
        Rectangle {
            id: islandCapsule
            y: 8
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.targetWidth
            height: root.targetHeight
            radius: root.targetRadius
            color: "#000000"
            opacity: 1.0
            clip: true
            border.width: 1
            border.color: root.expanded ? "#242426" : (restingMouse.containsMouse ? "#3A3A3E" : "#000000")

            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            // Consume clicks inside the expanded capsule so backdrop doesn't close it
            MouseArea {
                anchors.fill: parent
                enabled: root.expanded
                acceptedButtons: Qt.AllButtons
                hoverEnabled: true
                onPressed: function(m) { m.accepted = true; }
            }

            // ==================================================================
            // 1. RESTING PILL ("resting"): 96x30 silent -> 158x30 with MiniCava
            // ==================================================================
            Item {
                id: restingView
                visible: root.currentMode === "resting"
                anchors.fill: parent

                Text {
                    id: restingTimeText
                    y: Math.round((parent.height - height) / 2)
                    x: Services.cavaActive ? 16 : Math.round((parent.width - width) / 2)
                    Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    textFormat: Text.PlainText
                    text: Services.islandTimeText
                    color: "#FFFFFF"
                    font {
                        family: Theme.fontFamily
                        pixelSize: 13
                        weight: Font.DemiBold
                        letterSpacing: 0.4
                        features: ({ "tnum": 1 })
                    }
                    renderType: Text.NativeRendering
                }

                Item {
                    id: restingCavaSlot
                    visible: Services.cavaActive
                    width: 28
                    height: 16
                    anchors {
                        right: parent.right
                        rightMargin: 15
                        verticalCenter: parent.verticalCenter
                    }

                    MiniCava {
                        anchors.centerIn: parent
                    }
                }

                MouseArea {
                    id: restingMouse
                    anchors.fill: parent
                    enabled: !root.expanded
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: function(m) {
                        if (m.button === Qt.RightButton) {
                            Services.toggleIslandMode("sound");
                        } else if (m.button === Qt.MiddleButton) {
                            Services.mediaToggle();
                        } else {
                            Services.toggleIslandMode("hub");
                        }
                    }
                    onWheel: function(wheel) {
                        wheel.accepted = true;
                        if (wheel.angleDelta.y > 0) {
                            Services.adjustVolume(2);
                        } else if (wheel.angleDelta.y < 0) {
                            Services.adjustVolume(-2);
                        }
                    }
                }
            }

            // ==================================================================
            // 2. COMPACT SOUND / MUSIC POPUP ("sound": 360x156, radius 22)
            // ==================================================================
            Item {
                id: soundPopupView
                visible: root.currentMode === "sound"
                y: 14
                anchors.horizontalCenter: parent.horizontalCenter
                width: 332
                height: 128

                Column {
                    width: 332
                    spacing: 8

                    // Row 1 (48px): 48x48 Album Art + Title/Artist + Live MiniCava + Close
                    Item {
                        width: 332
                        height: 48

                        Rectangle {
                            id: soundArtBox
                            x: 0
                            y: 0
                            width: 48
                            height: 48
                            radius: 11
                            color: "#000000"
                            opacity: 1.0
                            border.width: 1
                            border.color: "#242426"

                            ClippingRectangle {
                                anchors.fill: parent
                                anchors.margins: 1
                                radius: 10
                                color: "#000000"
                                visible: soundArtImg.status === Image.Ready && Services.mediaArtUrl !== ""

                                Image {
                                    id: soundArtImg
                                    anchors.fill: parent
                                    source: root.toFileUrl(Services.mediaArtUrl)
                                    sourceSize: Qt.size(128, 128)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                }
                            }

                            OpticalGlyph {
                                visible: soundArtImg.status !== Image.Ready || Services.mediaArtUrl === ""
                                anchors.centerIn: parent
                                width: 22
                                height: 22
                                text: "󰎈"
                                paintedSize: 18
                                color: (Services.mediaPlaying || Services.cavaActive) ? "#7DC4E4" : "#8E8E93"
                            }
                        }

                        Column {
                            x: 58
                            y: Math.round((48 - height) / 2)
                            width: 204
                            spacing: 2

                            Text {
                                width: 204
                                textFormat: Text.PlainText
                                text: Services.mediaAvailable ? Services.mediaTitle : (Services.cavaActive ? "System Audio" : "Not Playing")
                                color: "#FFFFFF"
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: 12
                                    weight: Font.DemiBold
                                    features: ({ "tnum": 1 })
                                }
                                elide: Text.ElideRight
                            }

                            Text {
                                width: 204
                                textFormat: Text.PlainText
                                text: Services.mediaAvailable
                                    ? ((Services.mediaArtist !== "" ? Services.mediaArtist : Services.mediaIdentity) || "Media Player")
                                    : Services.audioSinkDescription
                                color: "#8E8E93"
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: 10
                                    features: ({ "tnum": 1 })
                                }
                                elide: Text.ElideRight
                            }
                        }

                        Item {
                            width: 28
                            height: 16
                            anchors {
                                right: soundCloseBtn.left
                                rightMargin: 8
                                verticalCenter: parent.verticalCenter
                            }
                            MiniCava {
                                anchors.centerIn: parent
                            }
                        }

                        Rectangle {
                            id: soundCloseBtn
                            width: 22
                            height: 22
                            radius: 11
                            anchors {
                                right: parent.right
                                top: parent.top
                            }
                            color: soundCloseMouse.containsMouse ? "#FFFFFF" : "#000000"
                            opacity: 1.0
                            border.width: 1
                            border.color: soundCloseMouse.containsMouse ? "#FFFFFF" : "#242426"
                            Text {
                                anchors.centerIn: parent
                                textFormat: Text.PlainText
                                text: "×"
                                color: soundCloseMouse.containsMouse ? "#000000" : "#8E8E93"
                                font { family: Theme.fontFamily; pixelSize: 12; weight: Font.Bold }
                            }
                            MouseArea {
                                id: soundCloseMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Services.closeIsland()
                            }
                        }
                    }

                    // Row 2 (32px): Hub Expand + Transport Controls (Prev / Play-Pause / Next) + Audio Output Switch
                    Item {
                        width: 332
                        height: 32

                        Rectangle {
                            width: 28
                            height: 28
                            radius: 14
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                            color: soundHubMouse.containsMouse ? "#FFFFFF" : "#000000"
                            opacity: 1.0
                            border.width: 1
                            border.color: soundHubMouse.containsMouse ? "#FFFFFF" : "#242426"
                            OpticalGlyph {
                                anchors.centerIn: parent
                                width: 13; height: 13
                                text: "󰕮"
                                paintedSize: 11
                                color: soundHubMouse.containsMouse ? "#000000" : "#8E8E93"
                            }
                            MouseArea {
                                id: soundHubMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Services.openIsland("hub")
                            }
                        }

                        Row {
                            id: soundTransportRow
                            height: 32
                            anchors.centerIn: parent
                            spacing: 8

                            Rectangle {
                                y: 2
                                width: 28
                                height: 28
                                radius: 14
                                color: "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: soundPrevMouse.containsMouse ? "#3A3A3E" : "#242426"
                                OpticalGlyph { anchors.centerIn: parent; width: 13; height: 13; text: "󰒮"; paintedSize: 11; color: "#FFFFFF" }
                                MouseArea { id: soundPrevMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Services.mediaPrev() }
                            }

                            Rectangle {
                                y: 0
                                width: 32
                                height: 32
                                radius: 16
                                color: "#FFFFFF"
                                opacity: 1.0
                                border.width: 1
                                border.color: "#FFFFFF"
                                scale: soundPlayMouse.pressed ? 0.92 : 1.0
                                Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                                OpticalGlyph {
                                    anchors.centerIn: parent
                                    width: 15; height: 15
                                    text: Services.mediaPlaying ? "󰏤" : "󰐊"
                                    paintedSize: 12.5
                                    color: "#000000"
                                }
                                MouseArea { id: soundPlayMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Services.mediaToggle() }
                            }

                            Rectangle {
                                y: 2
                                width: 28
                                height: 28
                                radius: 14
                                color: "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: soundNextMouse.containsMouse ? "#3A3A3E" : "#242426"
                                OpticalGlyph { anchors.centerIn: parent; width: 13; height: 13; text: "󰒭"; paintedSize: 11; color: "#FFFFFF" }
                                MouseArea { id: soundNextMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Services.mediaNext() }
                            }
                        }

                        // Audio Output Sink Switch Button
                        Rectangle {
                            width: 82
                            height: 28
                            radius: 14
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            color: sinkSwitchMouse.containsMouse ? "#FFFFFF" : "#000000"
                            opacity: 1.0
                            border.width: 1
                            border.color: sinkSwitchMouse.containsMouse ? "#FFFFFF" : "#242426"

                            Row {
                                height: 28
                                anchors.centerIn: parent
                                spacing: 5
                                OpticalGlyph {
                                    y: 8
                                    width: 12; height: 12
                                    text: "󰓃"
                                    paintedSize: 10.5
                                    color: sinkSwitchMouse.containsMouse ? "#000000" : "#7DC4E4"
                                }
                                Text {
                                    height: 28
                                    verticalAlignment: Text.AlignVCenter
                                    textFormat: Text.PlainText
                                    text: "Output"
                                    color: sinkSwitchMouse.containsMouse ? "#000000" : "#FFFFFF"
                                    font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold }
                                }
                            }

                            MouseArea {
                                id: sinkSwitchMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.switchAudioOutput()
                            }
                        }
                    }

                    // Row 3 (32px): Interactive PipeWire Volume Slider
                    Rectangle {
                        width: 332
                        height: 32
                        radius: 12
                        color: "#000000"
                        opacity: 1.0
                        border.width: 1
                        border.color: soundVolSliderMouse.containsMouse || soundVolSliderMouse.pressed ? "#3A3A3E" : "#242426"

                        Item {
                            anchors { fill: parent; leftMargin: 8; rightMargin: 10 }

                            Rectangle {
                                id: soundMuteBtn
                                width: 22
                                height: 22
                                radius: 11
                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                color: "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: soundMuteMouse.containsMouse ? "#3A3A3E" : "#000000"
                                OpticalGlyph {
                                    anchors.centerIn: parent
                                    width: 14; height: 14
                                    text: (Services.volumeMuted || Services.volumePercent <= 0) ? "" : (Services.volumePercent < 50 ? "" : "")
                                    paintedSize: 12
                                    color: Services.volumeMuted ? "#8E8E93" : "#7DC4E4"
                                }
                                MouseArea {
                                    id: soundMuteMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.toggleMute()
                                }
                            }

                            Item {
                                id: soundVolTrackArea
                                anchors {
                                    left: soundMuteBtn.right
                                    leftMargin: 8
                                    right: soundVolPctText.left
                                    rightMargin: 8
                                    top: parent.top
                                    bottom: parent.bottom
                                }

                                Rectangle {
                                    id: soundVolTrack
                                    width: parent.width
                                    height: 6
                                    radius: 3
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: "#000000"
                                    opacity: 1.0
                                    border.width: 1
                                    border.color: "#242426"

                                    Rectangle {
                                        width: Math.max(0, Math.min(parent.width, Math.round(parent.width * (Services.volumeMuted ? 0 : Services.volumePercent) / 100)))
                                        height: parent.height
                                        radius: 3
                                        color: Services.volumeMuted ? "#8E8E93" : "#7DC4E4"
                                        opacity: 1.0
                                    }
                                }

                                Rectangle {
                                    visible: soundVolSliderMouse.containsMouse || soundVolSliderMouse.pressed
                                    width: 12
                                    height: 12
                                    radius: 6
                                    y: Math.round((parent.height - height) / 2)
                                    x: Math.max(0, Math.min(parent.width - width, Math.round(parent.width * (Services.volumeMuted ? 0 : Services.volumePercent) / 100) - 6))
                                    color: "#FFFFFF"
                                    opacity: 1.0
                                    border.width: 1
                                    border.color: "#000000"
                                }

                                MouseArea {
                                    id: soundVolSliderMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: function(m) {
                                        root.setPipewireVolume(Math.round((m.x / Math.max(1, width)) * 100));
                                    }
                                    onPositionChanged: function(m) {
                                        if (pressed) root.setPipewireVolume(Math.round((m.x / Math.max(1, width)) * 100));
                                    }
                                    onWheel: function(w) {
                                        w.accepted = true;
                                        root.setPipewireVolume(Services.volumePercent + (w.angleDelta.y > 0 ? 2 : -2));
                                    }
                                }
                            }

                            Text {
                                id: soundVolPctText
                                width: 38
                                horizontalAlignment: Text.AlignRight
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                textFormat: Text.PlainText
                                text: Services.volumeMuted ? "Mute" : (String(Services.volumePercent) + "%")
                                color: Services.volumeMuted ? "#8E8E93" : "#FFFFFF"
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: 10
                                    weight: Font.DemiBold
                                    features: ({ "tnum": 1 })
                                }
                            }
                        }
                    }
                }
            }

            // ==================================================================
            // 3. COMPACT WALLPAPER FILMSTRIP ("walls": 540x210, radius 22)
            // ==================================================================
            Item {
                id: wallsPopupView
                visible: root.currentMode === "walls"
                y: 14
                anchors.horizontalCenter: parent.horizontalCenter
                width: 512
                height: 182

                Column {
                    width: 512
                    spacing: 9

                    // Header (26px): "Wallpaper" + active theme + Random + Hub + Close
                    Item {
                        width: 512
                        height: 26

                        Row {
                            height: 26
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                            spacing: 8

                            Text {
                                height: 26
                                verticalAlignment: Text.AlignVCenter
                                textFormat: Text.PlainText
                                text: "Wallpaper"
                                color: "#FFFFFF"
                                font { family: Theme.fontFamily; pixelSize: 12; weight: Font.Bold }
                            }

                            Text {
                                height: 26
                                verticalAlignment: Text.AlignVCenter
                                textFormat: Text.PlainText
                                text: "·  " + Theme.displayName
                                color: "#8E8E93"
                                font { family: Theme.fontFamily; pixelSize: 11; weight: Font.Medium }
                            }
                        }

                        Row {
                            height: 26
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 6

                            Rectangle {
                                y: 1
                                width: 78
                                height: 24
                                radius: 12
                                color: compactRandWallMouse.containsMouse ? "#FFFFFF" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: compactRandWallMouse.containsMouse ? "#FFFFFF" : "#242426"
                                Text {
                                    anchors.centerIn: parent
                                    textFormat: Text.PlainText
                                    text: "󰒝 Random"
                                    color: compactRandWallMouse.containsMouse ? "#000000" : "#FFFFFF"
                                    font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold }
                                }
                                MouseArea {
                                    id: compactRandWallMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectRandomWallPreview()
                                }
                            }

                            Rectangle {
                                y: 1
                                width: 24
                                height: 24
                                radius: 12
                                color: wallsHubMouse.containsMouse ? "#FFFFFF" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: wallsHubMouse.containsMouse ? "#FFFFFF" : "#242426"
                                OpticalGlyph {
                                    anchors.centerIn: parent
                                    width: 12; height: 12
                                    text: "󰕮"
                                    paintedSize: 10.5
                                    color: wallsHubMouse.containsMouse ? "#000000" : "#8E8E93"
                                }
                                MouseArea {
                                    id: wallsHubMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.openIsland("hub")
                                }
                            }

                            Rectangle {
                                y: 1
                                width: 24
                                height: 24
                                radius: 12
                                color: wallsCloseMouse.containsMouse ? "#FFFFFF" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: wallsCloseMouse.containsMouse ? "#FFFFFF" : "#242426"
                                Text {
                                    anchors.centerIn: parent
                                    textFormat: Text.PlainText
                                    text: "×"
                                    color: wallsCloseMouse.containsMouse ? "#000000" : "#8E8E93"
                                    font { family: Theme.fontFamily; pixelSize: 12; weight: Font.Bold }
                                }
                                MouseArea {
                                    id: wallsCloseMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.closeIsland()
                                }
                            }
                        }
                    }

                    // Horizontal 16:9 Filmstrip / Carousel (114px)
                    Item {
                        width: 512
                        height: 114

                        ListView {
                            id: wallsFilmstrip
                            anchors.fill: parent
                            orientation: ListView.Horizontal
                            spacing: 10
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: Services.wallpaperItems

                            delegate: Item {
                                id: stripCell
                                required property var modelData
                                required property int index
                                readonly property bool isCurrent: Services.currentWallpaper === String(modelData.path || "")
                                readonly property bool isSelected: root.wallsSelectedIndex === index

                                width: 164
                                height: 114

                                Rectangle {
                                    y: (stripCell.isSelected || stripCell.isCurrent) ? 2 : 7
                                    width: 164
                                    height: (stripCell.isSelected || stripCell.isCurrent) ? 108 : 98
                                    Behavior on y { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                    Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                    radius: 12
                                    color: "#000000"
                                    opacity: 1.0
                                    border.width: (stripCell.isCurrent || stripCell.isSelected) ? 2 : 1
                                    border.color: stripCell.isCurrent
                                        ? "#7DC4E4"
                                        : (stripCell.isSelected ? "#FFFFFF" : (stripCellMouse.containsMouse ? "#3A3A3E" : "#242426"))

                                    ClippingRectangle {
                                        anchors.fill: parent
                                        anchors.margins: (stripCell.isCurrent || stripCell.isSelected) ? 2 : 1
                                        radius: 10
                                        color: "#000000"

                                        Image {
                                            id: stripThumbImg
                                            property bool useFallback: false
                                            anchors.fill: parent
                                            source: root.toFileUrl(useFallback ? String(stripCell.modelData.path || "") : String(stripCell.modelData.thumb || stripCell.modelData.path || ""))
                                            sourceSize: Qt.size(320, 180)
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            cache: true
                                            onStatusChanged: {
                                                if (status === Image.Error && !useFallback && stripCell.modelData.path !== stripCell.modelData.thumb) {
                                                    useFallback = true;
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        visible: stripCell.isCurrent
                                        anchors { top: parent.top; right: parent.right; margins: 6 }
                                        width: 46
                                        height: 18
                                        radius: 9
                                        color: "#7DC4E4"
                                        opacity: 1.0
                                        border.width: 1
                                        border.color: "#7DC4E4"
                                        Text {
                                            anchors.centerIn: parent
                                            textFormat: Text.PlainText
                                            text: "Active"
                                            color: "#000000"
                                            font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Bold }
                                        }
                                    }

                                    Rectangle {
                                        visible: !stripCell.isCurrent && stripCell.isSelected
                                        anchors { top: parent.top; right: parent.right; margins: 6 }
                                        width: 52
                                        height: 18
                                        radius: 9
                                        color: "#000000"
                                        opacity: 1.0
                                        border.width: 1
                                        border.color: "#FFFFFF"
                                        Text {
                                            anchors.centerIn: parent
                                            textFormat: Text.PlainText
                                            text: "↵ Enter"
                                            color: "#FFFFFF"
                                            font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Bold }
                                        }
                                    }

                                    // Strict preview-only click: moves highlight & focuses island so Enter applies!
                                    MouseArea {
                                        id: stripCellMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.selectWallIndex(stripCell.index);
                                            root.clearThemeInputFocus();
                                        }
                                    }
                                }
                            }

                            WheelHandler {
                                onWheel: function(ev) {
                                    ev.accepted = true;
                                    root.stepWallSelection(ev.angleDelta.y > 0 ? -1 : 1);
                                }
                            }
                        }

                        Text {
                            visible: wallsFilmstrip.count === 0
                            anchors.centerIn: parent
                            textFormat: Text.PlainText
                            text: "Scanning ~/Pictures/wallpaper…"
                            color: "#8E8E93"
                            font { family: Theme.fontFamily; pixelSize: 11 }
                        }
                    }

                    // Footer (24px): Selected filename on left + index counter & Enter-to-apply hint on right
                    Item {
                        width: 512
                        height: 24

                        Text {
                            width: 272
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                            textFormat: Text.PlainText
                            text: {
                                const items = Services.wallpaperItems || [];
                                if (root.wallsSelectedIndex >= 0 && root.wallsSelectedIndex < items.length && items[root.wallsSelectedIndex]) {
                                    return String(items[root.wallsSelectedIndex].name || "");
                                }
                                return Services.currentWallpaper !== "" ? String(Services.currentWallpaper.split("/").pop() || "") : "Select wallpaper";
                            }
                            color: "#FFFFFF"
                            font { family: Theme.fontFamily; pixelSize: 11; weight: Font.Medium }
                            elide: Text.ElideRight
                        }

                        Row {
                            height: 24
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 4

                            Text {
                                height: 24
                                verticalAlignment: Text.AlignVCenter
                                textFormat: Text.PlainText
                                text: Services.wallpaperItems.length > 0
                                    ? ((root.wallsSelectedIndex + 1) + "/" + Services.wallpaperItems.length + "  ·  ←/→ browse ·")
                                    : "0/0  ·"
                                color: "#8E8E93"
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: 10
                                    features: ({ "tnum": 1 })
                                }
                            }

                            Text {
                                height: 24
                                verticalAlignment: Text.AlignVCenter
                                textFormat: Text.PlainText
                                text: "↵ Enter to apply"
                                color: "#7DC4E4"
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: 10
                                    weight: Font.DemiBold
                                    features: ({ "tnum": 1 })
                                }
                            }
                        }
                    }
                }
            }

            // ==================================================================
            // 4. COMPACT THEME & ICON SWITCHER ("theme": 430x276, radius 22)
            // ==================================================================
            Item {
                id: themePopupView
                visible: root.currentMode === "theme"
                y: 14
                anchors.horizontalCenter: parent.horizontalCenter
                width: 402
                height: 248

                Column {
                    width: 402
                    spacing: 6

                    // Row 1 (30px): Light-Blue Glass vs Dark/Grey Glass Switcher Pills + Hub + Close
                    Item {
                        width: 402
                        height: 30

                        Row {
                            height: 30
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                            spacing: 6

                            Rectangle {
                                width: 164
                                height: 30
                                radius: 12
                                color: Services.iconVariant === "blue" ? "#7DC4E4" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: Services.iconVariant === "blue" ? "#7DC4E4" : (blueGlassPillMouse.containsMouse ? "#3A3A3E" : "#242426")
                                Text {
                                    anchors.centerIn: parent
                                    textFormat: Text.PlainText
                                    text: "Light-Blue Glass"
                                    color: Services.iconVariant === "blue" ? "#000000" : "#FFFFFF"
                                    font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold }
                                }
                                MouseArea {
                                    id: blueGlassPillMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.setIconVariant("blue")
                                }
                            }

                            Rectangle {
                                width: 164
                                height: 30
                                radius: 12
                                color: Services.iconVariant === "dark" ? "#FFFFFF" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: Services.iconVariant === "dark" ? "#FFFFFF" : (darkGlassPillMouse.containsMouse ? "#3A3A3E" : "#242426")
                                Text {
                                    anchors.centerIn: parent
                                    textFormat: Text.PlainText
                                    text: "Dark & Grey Glass"
                                    color: Services.iconVariant === "dark" ? "#000000" : "#FFFFFF"
                                    font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold }
                                }
                                MouseArea {
                                    id: darkGlassPillMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.setIconVariant("dark")
                                }
                            }
                        }

                        Row {
                            height: 30
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 6

                            Rectangle {
                                y: 1
                                width: 28
                                height: 28
                                radius: 14
                                color: themeHubMouse.containsMouse ? "#FFFFFF" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: themeHubMouse.containsMouse ? "#FFFFFF" : "#242426"
                                OpticalGlyph {
                                    anchors.centerIn: parent
                                    width: 12; height: 12
                                    text: "󰕮"
                                    paintedSize: 10.5
                                    color: themeHubMouse.containsMouse ? "#000000" : "#8E8E93"
                                }
                                MouseArea {
                                    id: themeHubMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.openIsland("hub")
                                }
                            }

                            Rectangle {
                                y: 1
                                width: 28
                                height: 28
                                radius: 14
                                color: themeCloseMouse.containsMouse ? "#FFFFFF" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: themeCloseMouse.containsMouse ? "#FFFFFF" : "#242426"
                                Text {
                                    anchors.centerIn: parent
                                    textFormat: Text.PlainText
                                    text: "×"
                                    color: themeCloseMouse.containsMouse ? "#000000" : "#8E8E93"
                                    font { family: Theme.fontFamily; pixelSize: 13; weight: Font.Bold }
                                }
                                MouseArea {
                                    id: themeCloseMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.closeIsland()
                                }
                            }
                        }
                    }

                    // Row 2 (30px): Search Themes Input + Counter
                    Rectangle {
                        width: 402
                        height: 30
                        radius: 11
                        color: "#000000"
                        opacity: 1.0
                        border.width: 1
                        border.color: themeSearchInput.activeFocus ? "#3A3A3E" : "#242426"

                        Item {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }

                            OpticalGlyph {
                                id: themeSearchGlyph
                                width: 13; height: 13
                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                text: "󰍉"
                                paintedSize: 11
                                color: themeSearchInput.activeFocus ? "#7DC4E4" : "#8E8E93"
                            }

                            TextInput {
                                id: themeSearchInput
                                anchors {
                                    left: themeSearchGlyph.right
                                    leftMargin: 8
                                    right: themeCountLabel.left
                                    rightMargin: 8
                                    verticalCenter: parent.verticalCenter
                                }
                                color: "#FFFFFF"
                                selectionColor: "#7DC4E4"
                                selectedTextColor: "#000000"
                                clip: true
                                font { family: Theme.fontFamily; pixelSize: 11 }
                                text: root.themeSearchQuery
                                onTextEdited: {
                                    root.themeSearchQuery = text;
                                    root.themeSelectedIndex = 0;
                                    compactThemeList.contentY = 0;
                                    root.syncSelectedThemePreview();
                                }
                                Keys.onPressed: function(ev) {
                                    if (ev.key === Qt.Key_Escape) {
                                        ev.accepted = true;
                                        Services.closeIsland();
                                    } else if (ev.key === Qt.Key_Up || (ev.key === Qt.Key_P && (ev.modifiers & Qt.ControlModifier))) {
                                        ev.accepted = true;
                                        root.stepThemeSelection(-1, compactThemeList);
                                    } else if (ev.key === Qt.Key_Down || (ev.key === Qt.Key_N && (ev.modifiers & Qt.ControlModifier))) {
                                        ev.accepted = true;
                                        root.stepThemeSelection(1, compactThemeList);
                                    } else if (ev.key === Qt.Key_PageUp) {
                                        ev.accepted = true;
                                        root.stepThemeSelection(-5, compactThemeList);
                                    } else if (ev.key === Qt.Key_PageDown) {
                                        ev.accepted = true;
                                        root.stepThemeSelection(5, compactThemeList);
                                    } else if (ev.key === Qt.Key_Tab) {
                                        ev.accepted = true;
                                        Services.setIconVariant(Services.iconVariant === "blue" ? "dark" : "blue");
                                    } else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                                        ev.accepted = true;
                                        root.applySelectedThemeNow();
                                    }
                                }

                                Text {
                                    visible: themeSearchInput.text === ""
                                    anchors.verticalCenter: parent.verticalCenter
                                    textFormat: Text.PlainText
                                    text: "Search themes…"
                                    color: "#8E8E93"
                                    font { family: Theme.fontFamily; pixelSize: 11 }
                                }
                            }

                            Text {
                                id: themeCountLabel
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                textFormat: Text.PlainText
                                text: root.filteredThemes.length > 0
                                    ? ((root.themeSelectedIndex + 1) + "/" + root.filteredThemes.length)
                                    : "0/0"
                                color: "#8E8E93"
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: 10
                                    features: ({ "tnum": 1 })
                                }
                            }
                        }
                    }

                    // Row 3 (154px): Keyboard-Navigable Theme List (Enter-only apply!)
                    ListView {
                        id: compactThemeList
                        width: 402
                        height: 154
                        spacing: 4
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.filteredThemes

                        delegate: Rectangle {
                            id: cThemeRow
                            required property var modelData
                            required property int index
                            readonly property bool isActive: Services.activeThemeSlug === String(modelData.slug || "") || Theme.themeName === String(modelData.slug || "")
                            readonly property bool isSelected: root.themeSelectedIndex === index
                            readonly property var dots: root.themeDotsFor(modelData)

                            width: 402
                            height: 36
                            radius: 11
                            color: "#000000"
                            opacity: 1.0
                            border.width: 1
                            border.color: isActive ? "#7DC4E4" : (isSelected ? "#FFFFFF" : (cThemeRowMouse.containsMouse ? "#3A3A3E" : "#242426"))

                            Item {
                                anchors { fill: parent; leftMargin: 11; rightMargin: 11 }

                                Row {
                                    height: 36
                                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                    spacing: 8

                                    Rectangle {
                                        y: 14
                                        width: 8
                                        height: 8
                                        radius: 4
                                        color: cThemeRow.isActive ? "#7DC4E4" : (cThemeRow.isSelected ? "#FFFFFF" : String(cThemeRow.modelData.accent || "#8E8E93"))
                                        opacity: 1.0
                                    }

                                    Text {
                                        width: 196
                                        height: 36
                                        verticalAlignment: Text.AlignVCenter
                                        textFormat: Text.PlainText
                                        text: String(cThemeRow.modelData.displayName || cThemeRow.modelData.slug || "")
                                        color: cThemeRow.isActive ? "#7DC4E4" : "#FFFFFF"
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: 11
                                            weight: (cThemeRow.isActive || cThemeRow.isSelected) ? Font.Bold : Font.Medium
                                        }
                                        elide: Text.ElideRight
                                    }
                                }

                                // Palette Color Dots (••••••) + Active / Apply ↵ Pill on Right
                                Row {
                                    height: 36
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    spacing: 6

                                    Row {
                                        height: 36
                                        spacing: 4

                                        Repeater {
                                            model: cThemeRow.dots
                                            delegate: Rectangle {
                                                id: cDot
                                                required property var modelData
                                                y: 14
                                                width: 8
                                                height: 8
                                                radius: 4
                                                color: String(cDot.modelData || "#8E8E93")
                                                opacity: 1.0
                                                border.width: 1
                                                border.color: "#242426"
                                            }
                                        }
                                    }

                                    Rectangle {
                                        visible: cThemeRow.isActive
                                        y: 8
                                        width: 48
                                        height: 20
                                        radius: 10
                                        color: "#7DC4E4"
                                        opacity: 1.0
                                        border.width: 1
                                        border.color: "#7DC4E4"
                                        Text {
                                            anchors.centerIn: parent
                                            textFormat: Text.PlainText
                                            text: "Active"
                                            color: "#000000"
                                            font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Bold }
                                        }
                                    }

                                    Rectangle {
                                        visible: !cThemeRow.isActive && cThemeRow.isSelected
                                        y: 8
                                        width: 56
                                        height: 20
                                        radius: 10
                                        color: cThemeApplyMouse.containsMouse ? "#FFFFFF" : "#000000"
                                        opacity: 1.0
                                        border.width: 1
                                        border.color: "#FFFFFF"
                                        Text {
                                            anchors.centerIn: parent
                                            textFormat: Text.PlainText
                                            text: "Apply ↵"
                                            color: cThemeApplyMouse.containsMouse ? "#000000" : "#FFFFFF"
                                            font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Bold }
                                        }
                                    }
                                }
                            }

                            // Row click focuses/highlights without changing theme; double-click applies
                            MouseArea {
                                id: cThemeRowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.themeSelectedIndex = cThemeRow.index;
                                    root.syncSelectedThemePreview();
                                    themeSearchInput.forceActiveFocus();
                                }
                                onDoubleClicked: {
                                    root.themeSelectedIndex = cThemeRow.index;
                                    root.syncSelectedThemePreview();
                                    root.applySelectedThemeNow();
                                }
                            }

                            // Explicit Apply ↵ badge click applies immediately
                            MouseArea {
                                id: cThemeApplyMouse
                                visible: !cThemeRow.isActive && cThemeRow.isSelected
                                enabled: visible
                                z: 2
                                width: 56
                                height: 20
                                anchors { right: parent.right; rightMargin: 11; verticalCenter: parent.verticalCenter }
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.themeSelectedIndex = cThemeRow.index;
                                    root.syncSelectedThemePreview();
                                    root.applySelectedThemeNow();
                                }
                            }
                        }

                        Text {
                            visible: compactThemeList.count === 0
                            anchors.centerIn: parent
                            textFormat: Text.PlainText
                            text: "No matching themes"
                            color: "#8E8E93"
                            font { family: Theme.fontFamily; pixelSize: 11 }
                        }
                    }

                    // Row 4 (16px): Subtle Active Theme & Enter-to-Apply Hint Footer
                    Item {
                        width: 402
                        height: 16

                        Text {
                            width: 196
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                            textFormat: Text.PlainText
                            text: "Active: " + Theme.displayName
                            color: "#8E8E93"
                            font { family: Theme.fontFamily; pixelSize: 10; weight: Font.Medium }
                            elide: Text.ElideRight
                        }

                        Row {
                            height: 16
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 4

                            Text {
                                height: 16
                                verticalAlignment: Text.AlignVCenter
                                textFormat: Text.PlainText
                                text: "↑/↓ browse  ·"
                                color: "#8E8E93"
                                font { family: Theme.fontFamily; pixelSize: 10; features: ({ "tnum": 1 }) }
                            }

                            Text {
                                height: 16
                                verticalAlignment: Text.AlignVCenter
                                textFormat: Text.PlainText
                                text: "↵ Enter to apply"
                                color: "#7DC4E4"
                                font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold; features: ({ "tnum": 1 }) }
                            }
                        }
                    }
                }
            }

            // ==================================================================
            // 5. COMPACT WI-FI & BLUETOOTH POPUP ("network"|"wifi"|"bt": 380x268/310)
            // ==================================================================
            Item {
                id: netPopupView
                visible: root.isCompactNet
                y: 14
                anchors.horizontalCenter: parent.horizontalCenter
                width: 352
                height: root.hasCompactBanner ? 282 : 240

                Column {
                    width: 352
                    spacing: 8

                    // Row 1 (30px): [ Wi-Fi ] | [ Bluetooth ] Segmented Switcher + Hub + Close
                    Item {
                        width: 352
                        height: 30

                        Row {
                            height: 30
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                            spacing: 6

                            Rectangle {
                                width: 138
                                height: 30
                                radius: 15
                                color: root.compactNetSubmode === "wifi" ? "#FFFFFF" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: root.compactNetSubmode === "wifi" ? "#FFFFFF" : (segWifiMouse.containsMouse ? "#3A3A3E" : "#242426")

                                Row {
                                    height: 30
                                    anchors.centerIn: parent
                                    spacing: 6
                                    OpticalGlyph {
                                        y: 9
                                        width: 12; height: 12
                                        text: Services.wifiEnabled ? "󰤨" : "󰤮"
                                        paintedSize: 11
                                        color: root.compactNetSubmode === "wifi" ? "#000000" : (Services.wifiEnabled ? "#7DC4E4" : "#8E8E93")
                                    }
                                    Text {
                                        height: 30
                                        verticalAlignment: Text.AlignVCenter
                                        textFormat: Text.PlainText
                                        text: "Wi-Fi"
                                        color: root.compactNetSubmode === "wifi" ? "#000000" : "#FFFFFF"
                                        font { family: Theme.fontFamily; pixelSize: 11; weight: Font.DemiBold }
                                    }
                                }

                                MouseArea {
                                    id: segWifiMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.compactNetSubmode = "wifi";
                                        root.netSelectedIndex = 0;
                                        root.clearThemeInputFocus();
                                        Services.refreshWifiScan(false);
                                    }
                                }
                            }

                            Rectangle {
                                width: 138
                                height: 30
                                radius: 15
                                color: root.compactNetSubmode === "bt" ? "#FFFFFF" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: root.compactNetSubmode === "bt" ? "#FFFFFF" : (segBtMouse.containsMouse ? "#3A3A3E" : "#242426")

                                Row {
                                    height: 30
                                    anchors.centerIn: parent
                                    spacing: 6
                                    OpticalGlyph {
                                        y: 9
                                        width: 12; height: 12
                                        text: Services.btEnabled ? "" : "󰂲"
                                        paintedSize: 11
                                        color: root.compactNetSubmode === "bt" ? "#000000" : (Services.btEnabled ? "#7DC4E4" : "#8E8E93")
                                    }
                                    Text {
                                        height: 30
                                        verticalAlignment: Text.AlignVCenter
                                        textFormat: Text.PlainText
                                        text: "Bluetooth"
                                        color: root.compactNetSubmode === "bt" ? "#000000" : "#FFFFFF"
                                        font { family: Theme.fontFamily; pixelSize: 11; weight: Font.DemiBold }
                                    }
                                }

                                MouseArea {
                                    id: segBtMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.compactNetSubmode = "bt";
                                        root.netSelectedIndex = 0;
                                        root.clearThemeInputFocus();
                                        Services.refreshBluetoothDevices();
                                    }
                                }
                            }
                        }

                        Row {
                            height: 30
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 6

                            Rectangle {
                                y: 1
                                width: 28
                                height: 28
                                radius: 14
                                color: netHubMouse.containsMouse ? "#FFFFFF" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: netHubMouse.containsMouse ? "#FFFFFF" : "#242426"
                                OpticalGlyph {
                                    anchors.centerIn: parent
                                    width: 12; height: 12
                                    text: "󰕮"
                                    paintedSize: 10.5
                                    color: netHubMouse.containsMouse ? "#000000" : "#8E8E93"
                                }
                                MouseArea {
                                    id: netHubMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.openIsland("hub")
                                }
                            }

                            Rectangle {
                                y: 1
                                width: 28
                                height: 28
                                radius: 14
                                color: netCloseMouse.containsMouse ? "#FFFFFF" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: netCloseMouse.containsMouse ? "#FFFFFF" : "#242426"
                                Text {
                                    anchors.centerIn: parent
                                    textFormat: Text.PlainText
                                    text: "×"
                                    color: netCloseMouse.containsMouse ? "#000000" : "#8E8E93"
                                    font { family: Theme.fontFamily; pixelSize: 13; weight: Font.Bold }
                                }
                                MouseArea {
                                    id: netCloseMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.closeIsland()
                                }
                            }
                        }
                    }

                    // Row 2 (28px): Instant Radio Power Switch + Live Status + Scan + TUI
                    Item {
                        width: 352
                        height: 28

                        Row {
                            height: 28
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                            spacing: 8

                            Rectangle {
                                y: 2
                                width: 50
                                height: 24
                                radius: 12
                                readonly property bool radioOn: root.compactNetSubmode === "wifi" ? Services.wifiEnabled : Services.btEnabled
                                color: radioOn ? "#7DC4E4" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: radioOn ? "#7DC4E4" : (netPowerMouse.containsMouse ? "#3A3A3E" : "#242426")
                                Text {
                                    anchors.centerIn: parent
                                    textFormat: Text.PlainText
                                    text: parent.radioOn ? "ON" : "OFF"
                                    color: parent.radioOn ? "#000000" : "#8E8E93"
                                    font { family: Theme.fontFamily; pixelSize: 10; weight: Font.Bold }
                                }
                                MouseArea {
                                    id: netPowerMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.compactNetSubmode === "wifi") Services.toggleWifiRadio();
                                        else Services.toggleBluetoothPower();
                                    }
                                }
                            }

                            Text {
                                width: 176
                                height: 28
                                verticalAlignment: Text.AlignVCenter
                                textFormat: Text.PlainText
                                text: root.compactNetSubmode === "wifi"
                                    ? (Services.wifiStatusMessage !== ""
                                        ? Services.wifiStatusMessage
                                        : (Services.netConnected && Services.netType === "wifi"
                                            ? (Services.netSsid + (Services.netSignal > 0 ? (" · " + Services.netSignal + "%") : ""))
                                            : (Services.wifiEnabled ? "Select a network" : "Wi-Fi off")))
                                    : Services.btPrimaryDeviceLabel
                                color: (root.compactNetSubmode === "wifi" && Services.wifiStatusMessage !== "")
                                    || (root.compactNetSubmode === "bt" && (Services.btScanning || Services.btBusyMac !== "" || Services.btKeyMissingMac !== ""))
                                    ? "#7DC4E4" : "#8E8E93"
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: 10
                                    features: ({ "tnum": 1 })
                                }
                                elide: Text.ElideRight
                            }
                        }

                        Row {
                            height: 28
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 6

                            Rectangle {
                                y: 2
                                width: 54
                                height: 24
                                radius: 12
                                readonly property bool scanningNow: root.compactNetSubmode === "wifi" ? Services.wifiScanning : Services.btScanning
                                color: scanningNow ? "#FFFFFF" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: scanningNow ? "#FFFFFF" : (netScanMouse.containsMouse ? "#3A3A3E" : "#242426")
                                Text {
                                    anchors.centerIn: parent
                                    textFormat: Text.PlainText
                                    text: root.compactNetSubmode === "wifi"
                                        ? (Services.wifiScanning ? "…" : "Scan")
                                        : (Services.btScanning ? "Stop" : "Scan")
                                    color: parent.scanningNow ? "#000000" : "#FFFFFF"
                                    font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold }
                                }
                                MouseArea {
                                    id: netScanMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.compactNetSubmode === "wifi") Services.refreshWifiScan(true);
                                        else Services.btToggleScan();
                                    }
                                }
                            }

                            Rectangle {
                                y: 2
                                width: 50
                                height: 24
                                radius: 12
                                color: netTuiMouse.containsMouse ? "#7DC4E4" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: netTuiMouse.containsMouse ? "#7DC4E4" : "#242426"
                                Text {
                                    anchors.centerIn: parent
                                    textFormat: Text.PlainText
                                    text: root.compactNetSubmode === "wifi" && Services.wifiPasswordSsid !== "" ? "Setup" : "TUI"
                                    color: netTuiMouse.containsMouse ? "#000000" : "#7DC4E4"
                                    font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold }
                                }
                                MouseArea {
                                    id: netTuiMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Services.closeIsland();
                                        if (root.compactNetSubmode === "wifi") {
                                            if (Services.wifiPasswordSsid !== "") Services.openWifiAuthEditor();
                                            else Services.openNetworkTui();
                                        } else {
                                            Services.openBluetoothTui();
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Row 2B (34px): Bluetooth Status / br-connection-key-missing Banner
                    Rectangle {
                        visible: root.compactNetSubmode === "bt" && Services.btStatusMessage !== ""
                        width: 352
                        height: 34
                        radius: 12
                        color: "#000000"
                        opacity: 1.0
                        border.width: 1
                        border.color: Services.btKeyMissingMac !== "" ? "#7DC4E4" : "#3A3A3E"

                        Item {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }

                            OpticalGlyph {
                                id: cBtBannerIcon
                                width: 14; height: 14
                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                text: Services.btKeyMissingMac !== "" ? "󰂲" : ""
                                paintedSize: 12
                                color: "#7DC4E4"
                            }

                            Text {
                                anchors {
                                    left: cBtBannerIcon.right
                                    leftMargin: 8
                                    right: parent.right
                                    verticalCenter: parent.verticalCenter
                                }
                                textFormat: Text.PlainText
                                text: Services.btStatusMessage
                                color: Services.btKeyMissingMac !== "" ? "#FFFFFF" : "#7DC4E4"
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: 9
                                    weight: Services.btKeyMissingMac !== "" ? Font.DemiBold : Font.Medium
                                }
                            }
                        }
                    }

                    // Row 2C (34px): Inline Wi-Fi Passphrase Entry Bar
                    Rectangle {
                        visible: root.compactNetSubmode === "wifi" && Services.wifiPasswordSsid !== ""
                        width: 352
                        height: 34
                        radius: 12
                        color: "#000000"
                        opacity: 1.0
                        border.width: 1
                        border.color: "#7DC4E4"

                        Item {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 6 }

                            OpticalGlyph {
                                id: cWifiLockIcon
                                width: 13; height: 13
                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                text: "󰌾"
                                paintedSize: 11
                                color: "#7DC4E4"
                            }

                            TextInput {
                                id: compactWifiPassInput
                                anchors {
                                    left: cWifiLockIcon.right
                                    leftMargin: 8
                                    right: cWifiPassActions.left
                                    rightMargin: 6
                                    verticalCenter: parent.verticalCenter
                                }
                                color: "#FFFFFF"
                                selectionColor: "#7DC4E4"
                                selectedTextColor: "#000000"
                                echoMode: TextInput.Password
                                clip: true
                                font { family: Theme.fontFamily; pixelSize: 10 }
                                Keys.onPressed: function(ev) {
                                    if (ev.key === Qt.Key_Escape) {
                                        ev.accepted = true;
                                        compactWifiPassInput.text = "";
                                        Services.cancelWifiPassword();
                                        root.clearThemeInputFocus();
                                    } else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                                        ev.accepted = true;
                                        if (compactWifiPassInput.text !== "") {
                                            Services.connectWifi(Services.wifiPasswordSsid, compactWifiPassInput.text);
                                        }
                                    }
                                }

                                Text {
                                    visible: compactWifiPassInput.text === ""
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                    text: "Passphrase for " + Services.wifiPasswordSsid + "…"
                                    color: "#8E8E93"
                                    font { family: Theme.fontFamily; pixelSize: 10 }
                                }
                            }

                            Row {
                                id: cWifiPassActions
                                height: 22
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                spacing: 4

                                Rectangle {
                                    width: 44; height: 22; radius: 11
                                    color: "#7DC4E4"
                                    opacity: 1.0
                                    border.width: 1
                                    border.color: "#7DC4E4"
                                    Text {
                                        anchors.centerIn: parent
                                        textFormat: Text.PlainText
                                        text: Services.wifiConnectingSsid !== "" ? "…" : "Join"
                                        color: "#000000"
                                        font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Bold }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (compactWifiPassInput.text !== "") {
                                                Services.connectWifi(Services.wifiPasswordSsid, compactWifiPassInput.text);
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    width: 22; height: 22; radius: 11
                                    color: cWifiPassCancelMouse.containsMouse ? "#FFFFFF" : "#000000"
                                    opacity: 1.0
                                    border.width: 1
                                    border.color: cWifiPassCancelMouse.containsMouse ? "#FFFFFF" : "#242426"
                                    Text {
                                        anchors.centerIn: parent
                                        textFormat: Text.PlainText
                                        text: "×"
                                        color: cWifiPassCancelMouse.containsMouse ? "#000000" : "#8E8E93"
                                        font { family: Theme.fontFamily; pixelSize: 11; weight: Font.Bold }
                                    }
                                    MouseArea {
                                        id: cWifiPassCancelMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            compactWifiPassInput.text = "";
                                            Services.cancelWifiPassword();
                                            root.clearThemeInputFocus();
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Row 3 (166px): Scrollable SSID or Bluetooth Device List
                    Item {
                        width: 352
                        height: 166

                        ListView {
                            id: compactWifiList
                            visible: root.compactNetSubmode === "wifi"
                            anchors.fill: parent
                            spacing: 4
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: Services.wifiNetworks

                            delegate: Rectangle {
                                id: cWifiRow
                                required property var modelData
                                required property int index
                                readonly property bool isSel: root.netSelectedIndex === index

                                width: 352
                                height: 36
                                radius: 12
                                color: "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: modelData.inUse ? "#7DC4E4" : ((isSel || cWifiRowMouse.containsMouse) ? "#3A3A3E" : "#242426")

                                Item {
                                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }

                                    OpticalGlyph {
                                        id: cWifiSigIcon
                                        width: 15; height: 15
                                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                        text: cWifiRow.modelData.signal >= 65 ? "󰤨" : (cWifiRow.modelData.signal >= 40 ? "󰤥" : "󰤢")
                                        paintedSize: 13
                                        color: cWifiRow.modelData.inUse ? "#7DC4E4" : "#FFFFFF"
                                    }

                                    Text {
                                        anchors {
                                            left: cWifiSigIcon.right
                                            leftMargin: 9
                                            right: cWifiPctText.left
                                            rightMargin: 8
                                            verticalCenter: parent.verticalCenter
                                        }
                                        textFormat: Text.PlainText
                                        text: String(cWifiRow.modelData.ssid || "")
                                        color: "#FFFFFF"
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: 11
                                            weight: cWifiRow.modelData.inUse ? Font.DemiBold : Font.Normal
                                        }
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        id: cWifiPctText
                                        width: 44
                                        horizontalAlignment: Text.AlignRight
                                        anchors {
                                            right: cWifiActionPill.left
                                            rightMargin: 8
                                            verticalCenter: parent.verticalCenter
                                        }
                                        textFormat: Text.PlainText
                                        text: (cWifiRow.modelData.secured ? "󰌾 " : "") + String(cWifiRow.modelData.signal) + "%"
                                        color: "#8E8E93"
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: 9
                                            features: ({ "tnum": 1 })
                                        }
                                    }

                                    Rectangle {
                                        id: cWifiActionPill
                                        width: 56
                                        height: 22
                                        radius: 11
                                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                        color: cWifiRow.modelData.inUse ? "#7DC4E4" : (cWifiRowMouse.containsMouse ? "#FFFFFF" : "#000000")
                                        opacity: 1.0
                                        border.width: 1
                                        border.color: cWifiRow.modelData.inUse ? "#7DC4E4" : "#242426"
                                        Text {
                                            anchors.centerIn: parent
                                            textFormat: Text.PlainText
                                            text: Services.wifiConnectingSsid === String(cWifiRow.modelData.ssid || "")
                                                ? "…"
                                                : (cWifiRow.modelData.inUse ? "Active" : "Join")
                                            color: (cWifiRow.modelData.inUse || cWifiRowMouse.containsMouse) ? "#000000" : "#FFFFFF"
                                            font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Bold }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: cWifiRowMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.netSelectedIndex = cWifiRow.index;
                                        if (!cWifiRow.modelData.inUse) Services.connectWifi(String(cWifiRow.modelData.ssid || ""), "");
                                    }
                                }
                            }

                            Text {
                                visible: compactWifiList.count === 0
                                anchors.centerIn: parent
                                textFormat: Text.PlainText
                                text: !Services.wifiEnabled ? "Wi-Fi is turned off" : (Services.wifiScanning ? "Scanning nearby networks…" : "No Wi-Fi networks found")
                                color: "#8E8E93"
                                font { family: Theme.fontFamily; pixelSize: 11 }
                            }
                        }

                        ListView {
                            id: compactBtList
                            visible: root.compactNetSubmode === "bt"
                            anchors.fill: parent
                            spacing: 4
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: Services.btDevices

                            delegate: Rectangle {
                                id: cBtRow
                                required property var modelData
                                required property int index
                                readonly property string devMac: String(modelData.mac || modelData.address || "")
                                readonly property bool isConn: Boolean(modelData.connected)
                                readonly property bool isPaired: Boolean(modelData.paired)
                                readonly property bool isKeyMissing: devMac !== "" && devMac === Services.btKeyMissingMac
                                readonly property bool isBusy: devMac !== "" && devMac === Services.btBusyMac
                                readonly property bool isSel: root.netSelectedIndex === index
                                readonly property int batPct: (typeof modelData.battery === "number" && modelData.battery >= 0) ? modelData.battery : -1

                                width: 352
                                height: 36
                                radius: 12
                                color: "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: (isConn || isKeyMissing) ? "#7DC4E4" : ((isSel || cBtRowMouse.containsMouse) ? "#3A3A3E" : "#242426")

                                MouseArea {
                                    id: cBtRowMouse
                                    z: 0
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.netSelectedIndex = cBtRow.index;
                                        Services.btToggleDevice(cBtRow.devMac);
                                    }
                                }

                                Item {
                                    z: 1
                                    anchors { fill: parent; leftMargin: 10; rightMargin: 8 }

                                    OpticalGlyph {
                                        id: cBtIcon
                                        width: 15; height: 15
                                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                        text: String(cBtRow.modelData.glyph || (cBtRow.isConn ? "󰂱" : ""))
                                        paintedSize: 13
                                        color: (cBtRow.isConn || cBtRow.isKeyMissing) ? "#7DC4E4" : (cBtRow.isPaired ? "#FFFFFF" : "#8E8E93")
                                    }

                                    Text {
                                        anchors {
                                            left: cBtIcon.right
                                            leftMargin: 8
                                            right: cBtRightControls.left
                                            rightMargin: 6
                                            verticalCenter: parent.verticalCenter
                                        }
                                        textFormat: Text.PlainText
                                        text: String(cBtRow.modelData.name || cBtRow.devMac || "Device")
                                        color: "#FFFFFF"
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: 11
                                            weight: (cBtRow.isConn || cBtRow.isKeyMissing) ? Font.DemiBold : Font.Normal
                                        }
                                        elide: Text.ElideRight
                                    }

                                    Row {
                                        id: cBtRightControls
                                        height: 22
                                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                        spacing: 5

                                        Text {
                                            visible: !cBtRow.isKeyMissing
                                            height: 22
                                            verticalAlignment: Text.AlignVCenter
                                            textFormat: Text.PlainText
                                            text: cBtRow.isBusy
                                                ? "…"
                                                : (cBtRow.batPct >= 0
                                                    ? (String(cBtRow.batPct) + "%")
                                                    : (cBtRow.isPaired ? (cBtRow.isConn ? "" : "Paired") : "New"))
                                            color: (cBtRow.isBusy || !cBtRow.isPaired) ? "#7DC4E4" : "#8E8E93"
                                            font {
                                                family: Theme.fontFamily
                                                pixelSize: 9
                                                features: ({ "tnum": 1 })
                                            }
                                        }

                                        // State 1: br-connection-key-missing -> [Re-pair] (#7DC4E4) + [Forget]
                                        Rectangle {
                                            visible: cBtRow.isKeyMissing
                                            width: 58; height: 22; radius: 11
                                            color: "#7DC4E4"
                                            opacity: 1.0
                                            border.width: 1
                                            border.color: "#7DC4E4"
                                            Text {
                                                anchors.centerIn: parent
                                                textFormat: Text.PlainText
                                                text: cBtRow.isBusy ? "…" : "Re-pair"
                                                color: "#000000"
                                                font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Bold }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.netSelectedIndex = cBtRow.index;
                                                    Services.btRepairDevice(cBtRow.devMac);
                                                }
                                            }
                                        }

                                        Rectangle {
                                            visible: cBtRow.isKeyMissing
                                            width: 48; height: 22; radius: 11
                                            color: cBtKeyForgetMouse.containsMouse ? "#FFFFFF" : "#000000"
                                            opacity: 1.0
                                            border.width: 1
                                            border.color: cBtKeyForgetMouse.containsMouse ? "#FFFFFF" : "#3A3A3E"
                                            Text {
                                                anchors.centerIn: parent
                                                textFormat: Text.PlainText
                                                text: "Forget"
                                                color: cBtKeyForgetMouse.containsMouse ? "#000000" : "#8E8E93"
                                                font { family: Theme.fontFamily; pixelSize: 9; weight: Font.DemiBold }
                                            }
                                            MouseArea {
                                                id: cBtKeyForgetMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Services.btForget(cBtRow.devMac)
                                            }
                                        }

                                        // State 2: Paired -> [Disconnect / Connect] + [×] (Forget/Unpair)
                                        Rectangle {
                                            visible: !cBtRow.isKeyMissing && cBtRow.isPaired
                                            width: cBtRow.isConn ? 66 : 56
                                            height: 22
                                            radius: 11
                                            color: cBtRow.isConn ? "#7DC4E4" : (cBtConnMouse.containsMouse || cBtRowMouse.containsMouse ? "#FFFFFF" : "#000000")
                                            opacity: 1.0
                                            border.width: 1
                                            border.color: cBtRow.isConn ? "#7DC4E4" : "#242426"
                                            Text {
                                                anchors.centerIn: parent
                                                textFormat: Text.PlainText
                                                text: cBtRow.isBusy ? "…" : (cBtRow.isConn ? "Disconnect" : "Connect")
                                                color: (cBtRow.isConn || cBtConnMouse.containsMouse || cBtRowMouse.containsMouse) ? "#000000" : "#FFFFFF"
                                                font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Bold }
                                            }
                                            MouseArea {
                                                id: cBtConnMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.netSelectedIndex = cBtRow.index;
                                                    Services.btToggleDevice(cBtRow.devMac);
                                                }
                                            }
                                        }

                                        Rectangle {
                                            visible: !cBtRow.isKeyMissing && cBtRow.isPaired
                                            width: 22; height: 22; radius: 11
                                            color: cBtForgetXMouse.containsMouse ? "#FFFFFF" : "#000000"
                                            opacity: 1.0
                                            border.width: 1
                                            border.color: cBtForgetXMouse.containsMouse ? "#FFFFFF" : "#242426"
                                            Text {
                                                anchors.centerIn: parent
                                                textFormat: Text.PlainText
                                                text: "×"
                                                color: cBtForgetXMouse.containsMouse ? "#000000" : "#8E8E93"
                                                font { family: Theme.fontFamily; pixelSize: 11; weight: Font.Bold }
                                            }
                                            MouseArea {
                                                id: cBtForgetXMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Services.btForget(cBtRow.devMac)
                                            }
                                        }

                                        // State 3: Unpaired (discovered during scan) -> [Pair]
                                        Rectangle {
                                            visible: !cBtRow.isKeyMissing && !cBtRow.isPaired
                                            width: 50; height: 22; radius: 11
                                            color: (cBtPairMouse.containsMouse || cBtRowMouse.containsMouse) ? "#7DC4E4" : "#000000"
                                            opacity: 1.0
                                            border.width: 1
                                            border.color: "#7DC4E4"
                                            Text {
                                                anchors.centerIn: parent
                                                textFormat: Text.PlainText
                                                text: cBtRow.isBusy ? "…" : "Pair"
                                                color: (cBtPairMouse.containsMouse || cBtRowMouse.containsMouse) ? "#000000" : "#7DC4E4"
                                                font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Bold }
                                            }
                                            MouseArea {
                                                id: cBtPairMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.netSelectedIndex = cBtRow.index;
                                                    Services.btConnectOrPair(cBtRow.devMac);
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: compactBtList.count === 0
                                anchors.centerIn: parent
                                textFormat: Text.PlainText
                                text: !Services.btAvailable
                                    ? "No Bluetooth adapter detected"
                                    : (!Services.btEnabled ? "Bluetooth is turned off" : (Services.btScanning ? "Scanning for nearby devices…" : "No paired devices — click Scan"))
                                color: "#8E8E93"
                                font { family: Theme.fontFamily; pixelSize: 11 }
                            }
                        }
                    }
                }
            }

            // ==================================================================
            // 6. GOOGLE MATERIAL YOU / ANDROID PIXEL QUICK SETTINGS HUB ("hub": 436x408, radius 28)
            // ==================================================================
            Item {
                id: hubFullView
                visible: root.currentMode === "hub"
                y: 16
                anchors.horizontalCenter: parent.horizontalCenter
                width: 404
                height: 376

                Column {
                    width: 404
                    spacing: 10

                    // 1. Android Pixel Quick Settings Header (32px): Expressive Clock + Date | Stadium Chips
                    Item {
                        width: 404
                        height: 32

                        Row {
                            height: 32
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                            spacing: 9

                            Text {
                                height: 32
                                verticalAlignment: Text.AlignVCenter
                                textFormat: Text.PlainText
                                text: Services.islandTimeText
                                color: "#FFFFFF"
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: 20
                                    weight: Font.Bold
                                    features: ({ "tnum": 1 })
                                }
                            }

                            Text {
                                height: 32
                                verticalAlignment: Text.AlignVCenter
                                textFormat: Text.PlainText
                                text: Services.islandDateShortText
                                color: "#8E8E93"
                                font { family: Theme.fontFamily; pixelSize: 12; weight: Font.Medium }
                            }
                        }

                        Row {
                            height: 32
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 6

                            // Material Stadium Battery % Chip
                            Rectangle {
                                y: 2
                                width: 64
                                height: 28
                                radius: 14
                                color: "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: "#28282C"

                                Row {
                                    height: 28
                                    anchors.centerIn: parent
                                    spacing: 4

                                    OpticalGlyph {
                                        y: 8
                                        width: 12; height: 12
                                        text: Services.batteryCharging ? "󰂄" : (Services.batteryPercent <= 20 ? "󰁻" : "󰁹")
                                        paintedSize: 11
                                        color: Services.batteryCharging ? "#7DC4E4" : "#FFFFFF"
                                    }

                                    Text {
                                        height: 28
                                        verticalAlignment: Text.AlignVCenter
                                        textFormat: Text.PlainText
                                        text: String(Services.batteryPercent) + "%"
                                        color: "#FFFFFF"
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: 10
                                            weight: Font.DemiBold
                                            features: ({ "tnum": 1 })
                                        }
                                    }
                                }
                            }

                            // Material Circle Spotlight Chip
                            Rectangle {
                                y: 2
                                width: 28
                                height: 28
                                radius: 14
                                color: hubSpotMouse.containsMouse ? "#7DC4E4" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: hubSpotMouse.containsMouse ? "#7DC4E4" : "#28282C"

                                OpticalGlyph {
                                    anchors.centerIn: parent
                                    width: 13; height: 13
                                    text: "󰍉"
                                    paintedSize: 11.5
                                    color: hubSpotMouse.containsMouse ? "#000000" : "#7DC4E4"
                                }

                                MouseArea {
                                    id: hubSpotMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.openSpotlight()
                                }
                            }

                            // Material Circle Close Chip
                            Rectangle {
                                y: 2
                                width: 28
                                height: 28
                                radius: 14
                                color: hubCloseMouse.containsMouse ? "#FFFFFF" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: hubCloseMouse.containsMouse ? "#FFFFFF" : "#28282C"
                                Text {
                                    anchors.centerIn: parent
                                    textFormat: Text.PlainText
                                    text: "×"
                                    color: hubCloseMouse.containsMouse ? "#000000" : "#8E8E93"
                                    font { family: Theme.fontFamily; pixelSize: 14; weight: Font.Bold }
                                }
                                MouseArea {
                                    id: hubCloseMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.closeIsland()
                                }
                            }
                        }
                    }

                    // Subpage Material Navigation Bar (30px, visible when drilled into Internet/Bluetooth/Theme/Wallpaper)
                    Item {
                        visible: root.hubActiveTab !== "control"
                        width: 404
                        height: 30

                        Rectangle {
                            width: 74
                            height: 30
                            radius: 15
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                            color: hubBackMouse.containsMouse ? "#FFFFFF" : "#000000"
                            opacity: 1.0
                            border.width: 1
                            border.color: hubBackMouse.containsMouse ? "#FFFFFF" : "#28282C"

                            Text {
                                anchors.centerIn: parent
                                textFormat: Text.PlainText
                                text: "← Back"
                                color: hubBackMouse.containsMouse ? "#000000" : "#FFFFFF"
                                font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold }
                            }

                            MouseArea {
                                id: hubBackMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.hubActiveTab = "control";
                                    root.clearThemeInputFocus();
                                }
                            }
                        }

                        Row {
                            height: 30
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 6

                            Repeater {
                                model: [
                                    { id: "wifi", label: "Internet", icon: "󰤨" },
                                    { id: "bt", label: "Bluetooth", icon: "" },
                                    { id: "theme", label: "Theme", icon: "󰔎" },
                                    { id: "walls", label: "Walls", icon: "󰸉" }
                                ]
                                delegate: Rectangle {
                                    id: hubSubPill
                                    required property var modelData
                                    readonly property bool active: root.hubActiveTab === String(modelData.id || "")
                                    width: 76
                                    height: 30
                                    radius: 15
                                    color: active ? "#7DC4E4" : "#000000"
                                    opacity: 1.0
                                    border.width: 1
                                    border.color: active ? "#7DC4E4" : (hubSubPillMouse.containsMouse ? "#3A3A3E" : "#28282C")

                                    Row {
                                        height: 30
                                        anchors.centerIn: parent
                                        spacing: 4
                                        OpticalGlyph {
                                            y: 9
                                            width: 11; height: 11
                                            text: String(hubSubPill.modelData.icon || "")
                                            paintedSize: 10
                                            color: hubSubPill.active ? "#000000" : "#8E8E93"
                                        }
                                        Text {
                                            height: 30
                                            verticalAlignment: Text.AlignVCenter
                                            textFormat: Text.PlainText
                                            text: String(hubSubPill.modelData.label || "")
                                            color: hubSubPill.active ? "#000000" : "#FFFFFF"
                                            font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold }
                                        }
                                    }

                                    MouseArea {
                                        id: hubSubPillMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const tid = String(hubSubPill.modelData.id || "control");
                                            if (tid === "walls") {
                                                root.openHubWallsTab();
                                            } else {
                                                root.hubActiveTab = tid;
                                                if (tid === "theme") {
                                                    root.resetThemeSearchAndSync();
                                                    focusDelay.restart();
                                                } else {
                                                    root.clearThemeInputFocus();
                                                    if (tid === "wifi") Services.refreshWifiScan(false);
                                                    else if (tid === "bt") Services.refreshBluetoothDevices();
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ==============================================================
                    // HUB HOME ("control"): ANDROID PIXEL QUICK SETTINGS (334px)
                    // ==============================================================
                    Column {
                        visible: root.hubActiveTab === "control"
                        width: 404
                        spacing: 10

                        // A. Signature Android 2x2 Full-Stadium Quick Settings Tiles (height: 54px, radius: 27px)
                        Column {
                            width: 404
                            spacing: 8

                            Row {
                                width: 404
                                height: 54
                                spacing: 8

                                // Tile 1: Internet (Full-stadium #7DC4E4 when Wi-Fi ON, split toggle | › drill-down)
                                Rectangle {
                                    width: 198
                                    height: 54
                                    radius: 27
                                    color: Services.wifiEnabled ? "#7DC4E4" : "#000000"
                                    opacity: 1.0
                                    border.width: 1
                                    border.color: Services.wifiEnabled
                                        ? "#7DC4E4"
                                        : ((qsWifiToggleMouse.containsMouse || qsWifiDrillMouse.containsMouse) ? "#3A3A3E" : "#2A2A2E")

                                    Item {
                                        x: 0; y: 0
                                        width: 154; height: 54

                                        OpticalGlyph {
                                            x: 18
                                            y: 18
                                            width: 18; height: 18
                                            text: Services.wifiEnabled ? "󰤨" : "󰤮"
                                            paintedSize: 15
                                            color: Services.wifiEnabled ? "#000000" : "#FFFFFF"
                                        }

                                        Column {
                                            x: 44
                                            y: Math.round((54 - height) / 2)
                                            width: 104
                                            spacing: 1

                                            Text {
                                                width: 104
                                                textFormat: Text.PlainText
                                                text: "Internet"
                                                color: Services.wifiEnabled ? "#000000" : "#FFFFFF"
                                                font { family: Theme.fontFamily; pixelSize: 12; weight: Font.Bold }
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                width: 104
                                                textFormat: Text.PlainText
                                                text: !Services.wifiEnabled
                                                    ? "Off"
                                                    : (Services.netConnected && Services.netType === "wifi"
                                                        ? (Services.netSsid + (Services.netSignal > 0 ? (" · " + Services.netSignal + "%") : ""))
                                                        : (Services.netType === "ethernet" ? "Ethernet" : "Available"))
                                                color: Services.wifiEnabled ? "#000000" : "#8E8E93"
                                                font {
                                                    family: Theme.fontFamily
                                                    pixelSize: 10
                                                    weight: Font.Medium
                                                    features: ({ "tnum": 1 })
                                                }
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            id: qsWifiToggleMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Services.toggleWifiRadio()
                                        }
                                    }

                                    Rectangle {
                                        x: 155
                                        y: 14
                                        width: 1
                                        height: 26
                                        color: Services.wifiEnabled ? "#000000" : "#2A2A2E"
                                        opacity: 1.0
                                    }

                                    Item {
                                        x: 156; y: 0
                                        width: 42; height: 54

                                        Text {
                                            anchors.centerIn: parent
                                            textFormat: Text.PlainText
                                            text: "›"
                                            color: Services.wifiEnabled ? "#000000" : "#FFFFFF"
                                            font { family: Theme.fontFamily; pixelSize: 16; weight: Font.Bold }
                                        }

                                        MouseArea {
                                            id: qsWifiDrillMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.hubActiveTab = "wifi";
                                                Services.refreshWifiScan(false);
                                            }
                                        }
                                    }
                                }

                                // Tile 2: Bluetooth (Full-stadium #7DC4E4 when BT ON, split power | › drill-down)
                                Rectangle {
                                    width: 198
                                    height: 54
                                    radius: 27
                                    color: Services.btEnabled ? "#7DC4E4" : "#000000"
                                    opacity: 1.0
                                    border.width: 1
                                    border.color: Services.btEnabled
                                        ? "#7DC4E4"
                                        : ((qsBtToggleMouse.containsMouse || qsBtDrillMouse.containsMouse) ? "#3A3A3E" : "#2A2A2E")

                                    Item {
                                        x: 0; y: 0
                                        width: 154; height: 54

                                        OpticalGlyph {
                                            x: 18
                                            y: 18
                                            width: 18; height: 18
                                            text: Services.btEnabled ? (Services.btConnectedCount > 0 ? "󰂱" : "") : "󰂲"
                                            paintedSize: 15
                                            color: Services.btEnabled ? "#000000" : "#FFFFFF"
                                        }

                                        Column {
                                            x: 44
                                            y: Math.round((54 - height) / 2)
                                            width: 104
                                            spacing: 1

                                            Text {
                                                width: 104
                                                textFormat: Text.PlainText
                                                text: "Bluetooth"
                                                color: Services.btEnabled ? "#000000" : "#FFFFFF"
                                                font { family: Theme.fontFamily; pixelSize: 12; weight: Font.Bold }
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                width: 104
                                                textFormat: Text.PlainText
                                                text: !Services.btEnabled
                                                    ? "Off"
                                                    : (Services.btKeyMissingMac !== ""
                                                        ? "Key missing"
                                                        : (Services.btConnectedCount > 0
                                                            ? Services.btPrimaryDeviceLabel
                                                            : (Services.btScanning ? "Scanning…" : "On")))
                                                color: Services.btEnabled ? "#000000" : "#8E8E93"
                                                font {
                                                    family: Theme.fontFamily
                                                    pixelSize: 10
                                                    weight: Font.Medium
                                                    features: ({ "tnum": 1 })
                                                }
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            id: qsBtToggleMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Services.toggleBluetoothPower()
                                        }
                                    }

                                    Rectangle {
                                        x: 155
                                        y: 14
                                        width: 1
                                        height: 26
                                        color: Services.btEnabled ? "#000000" : "#2A2A2E"
                                        opacity: 1.0
                                    }

                                    Item {
                                        x: 156; y: 0
                                        width: 42; height: 54

                                        Text {
                                            anchors.centerIn: parent
                                            textFormat: Text.PlainText
                                            text: "›"
                                            color: Services.btEnabled ? "#000000" : "#FFFFFF"
                                            font { family: Theme.fontFamily; pixelSize: 16; weight: Font.Bold }
                                        }

                                        MouseArea {
                                            id: qsBtDrillMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.hubActiveTab = "bt";
                                                Services.refreshBluetoothDevices();
                                            }
                                        }
                                    }
                                }
                            }

                            Row {
                                width: 404
                                height: 54
                                spacing: 8

                                // Tile 3: Theme (Material #000000 stadium pill -> Enter-to-apply Theme Switcher)
                                Rectangle {
                                    width: 198
                                    height: 54
                                    radius: 27
                                    color: "#000000"
                                    opacity: 1.0
                                    border.width: 1
                                    border.color: qsThemeTileMouse.containsMouse ? "#3A3A3E" : "#2A2A2E"

                                    Rectangle {
                                        x: 11
                                        y: 11
                                        width: 32
                                        height: 32
                                        radius: 16
                                        color: qsThemeTileMouse.containsMouse ? "#7DC4E4" : "#000000"
                                        opacity: 1.0
                                        border.width: 1
                                        border.color: qsThemeTileMouse.containsMouse ? "#7DC4E4" : "#2A2A2E"

                                        OpticalGlyph {
                                            anchors.centerIn: parent
                                            width: 15; height: 15
                                            text: "󰔎"
                                            paintedSize: 13
                                            color: qsThemeTileMouse.containsMouse ? "#000000" : "#7DC4E4"
                                        }
                                    }

                                    Column {
                                        x: 51
                                        y: Math.round((54 - height) / 2)
                                        width: 116
                                        spacing: 1

                                        Text {
                                            width: 116
                                            textFormat: Text.PlainText
                                            text: "Theme"
                                            color: "#FFFFFF"
                                            font { family: Theme.fontFamily; pixelSize: 12; weight: Font.Bold }
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            width: 116
                                            textFormat: Text.PlainText
                                            text: Theme.displayName
                                            color: "#8E8E93"
                                            font { family: Theme.fontFamily; pixelSize: 10; weight: Font.Medium }
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Text {
                                        x: 174
                                        y: Math.round((54 - height) / 2)
                                        textFormat: Text.PlainText
                                        text: "›"
                                        color: "#8E8E93"
                                        font { family: Theme.fontFamily; pixelSize: 16; weight: Font.Bold }
                                    }

                                    MouseArea {
                                        id: qsThemeTileMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.hubActiveTab = "theme";
                                            root.resetThemeSearchAndSync();
                                            focusDelay.restart();
                                        }
                                    }
                                }

                                // Tile 4: Wallpaper (Material #000000 stadium pill -> Wallpaper Grid)
                                Rectangle {
                                    width: 198
                                    height: 54
                                    radius: 27
                                    color: "#000000"
                                    opacity: 1.0
                                    border.width: 1
                                    border.color: qsWallTileMouse.containsMouse ? "#3A3A3E" : "#2A2A2E"

                                    Rectangle {
                                        x: 11
                                        y: 11
                                        width: 32
                                        height: 32
                                        radius: 16
                                        color: qsWallTileMouse.containsMouse ? "#7DC4E4" : "#000000"
                                        opacity: 1.0
                                        border.width: 1
                                        border.color: qsWallTileMouse.containsMouse ? "#7DC4E4" : "#2A2A2E"

                                        OpticalGlyph {
                                            anchors.centerIn: parent
                                            width: 15; height: 15
                                            text: "󰸉"
                                            paintedSize: 13
                                            color: qsWallTileMouse.containsMouse ? "#000000" : "#7DC4E4"
                                        }
                                    }

                                    Column {
                                        x: 51
                                        y: Math.round((54 - height) / 2)
                                        width: 116
                                        spacing: 1

                                        Text {
                                            width: 116
                                            textFormat: Text.PlainText
                                            text: "Wallpaper"
                                            color: "#FFFFFF"
                                            font { family: Theme.fontFamily; pixelSize: 12; weight: Font.Bold }
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            width: 116
                                            textFormat: Text.PlainText
                                            text: Services.currentWallpaper !== ""
                                                ? String(Services.currentWallpaper.split("/").pop() || "Browse")
                                                : (String(Services.wallpaperItems.length) + " available")
                                            color: "#8E8E93"
                                            font { family: Theme.fontFamily; pixelSize: 10; weight: Font.Medium }
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Text {
                                        x: 174
                                        y: Math.round((54 - height) / 2)
                                        textFormat: Text.PlainText
                                        text: "›"
                                        color: "#8E8E93"
                                        font { family: Theme.fontFamily; pixelSize: 16; weight: Font.Bold }
                                    }

                                    MouseArea {
                                        id: qsWallTileMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.openHubWallsTab()
                                    }
                                }
                            }
                        }

                        // B. Signature Android Pixel Thick Full-Stadium Sliders (height: 36px, radius: 18px)
                        Column {
                            width: 404
                            spacing: 8

                            // 1. Android Pixel Brightness Stadium Slider (36px)
                            Rectangle {
                                width: 404
                                height: 36
                                radius: 18
                                color: "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: (hubBrightMouse.containsMouse || hubBrightMouse.pressed) ? "#3A3A3E" : "#28282C"

                                ClippingRectangle {
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    radius: 17
                                    color: "#000000"

                                    Rectangle {
                                        width: Services.brightnessPercent <= 0
                                            ? 0
                                            : Math.max(34, Math.min(parent.width, Math.round(parent.width * Services.brightnessPercent / 100)))
                                        height: parent.height
                                        radius: 17
                                        color: "#7DC4E4"
                                        opacity: 1.0
                                    }
                                }

                                OpticalGlyph {
                                    x: 11
                                    y: 10
                                    width: 16; height: 16
                                    text: Services.brightnessPercent < 40 ? "󰃞" : "󰃠"
                                    paintedSize: 14
                                    color: Services.brightnessPercent > 0 ? "#000000" : "#8E8E93"
                                }

                                Text {
                                    anchors {
                                        right: parent.right
                                        rightMargin: 14
                                        verticalCenter: parent.verticalCenter
                                    }
                                    textFormat: Text.PlainText
                                    text: String(Services.brightnessPercent) + "%"
                                    color: Services.brightnessPercent >= 88 ? "#000000" : "#FFFFFF"
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: 11
                                        weight: Font.Bold
                                        features: ({ "tnum": 1 })
                                    }
                                }

                                MouseArea {
                                    id: hubBrightMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: function(m) {
                                        root.setDisplayBrightness(Math.round((m.x / Math.max(1, width)) * 100));
                                    }
                                    onPositionChanged: function(m) {
                                        if (pressed) {
                                            root.setDisplayBrightness(Math.round((m.x / Math.max(1, width)) * 100));
                                        }
                                    }
                                    onWheel: function(w) {
                                        w.accepted = true;
                                        Services.adjustBrightness(w.angleDelta.y > 0 ? 4 : -4);
                                    }
                                }
                            }

                            // 2. Android Pixel Volume Stadium Slider (36px)
                            Rectangle {
                                id: hubVolPill
                                readonly property int effVol: Services.volumeMuted ? 0 : Services.volumePercent
                                width: 404
                                height: 36
                                radius: 18
                                color: "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: (hubVolMouse.containsMouse || hubVolMouse.pressed) ? "#3A3A3E" : "#28282C"

                                ClippingRectangle {
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    radius: 17
                                    color: "#000000"

                                    Rectangle {
                                        width: hubVolPill.effVol <= 0
                                            ? 0
                                            : Math.max(34, Math.min(parent.width, Math.round(parent.width * hubVolPill.effVol / 100)))
                                        height: parent.height
                                        radius: 17
                                        color: "#7DC4E4"
                                        opacity: 1.0
                                    }
                                }

                                OpticalGlyph {
                                    x: 11
                                    y: 10
                                    width: 16; height: 16
                                    text: (Services.volumeMuted || Services.volumePercent <= 0) ? "" : (Services.volumePercent < 50 ? "" : "")
                                    paintedSize: 14
                                    color: (!Services.volumeMuted && Services.volumePercent > 0) ? "#000000" : "#8E8E93"
                                }

                                Text {
                                    anchors {
                                        right: hubSinkCircle.left
                                        rightMargin: 8
                                        verticalCenter: parent.verticalCenter
                                    }
                                    textFormat: Text.PlainText
                                    text: Services.volumeMuted ? "Muted" : (String(Services.volumePercent) + "%")
                                    color: (!Services.volumeMuted && Services.volumePercent >= 82) ? "#000000" : "#FFFFFF"
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: 11
                                        weight: Font.Bold
                                        features: ({ "tnum": 1 })
                                    }
                                }

                                // Interactive Volume Track (between mute icon and output sink switcher)
                                MouseArea {
                                    id: hubVolMouse
                                    x: 36
                                    y: 0
                                    width: 332
                                    height: 36
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: function(m) {
                                        root.setPipewireVolume(Math.round(((m.x + 36) / 368) * 100));
                                    }
                                    onPositionChanged: function(m) {
                                        if (pressed) root.setPipewireVolume(Math.round(((m.x + 36) / 368) * 100));
                                    }
                                    onWheel: function(w) {
                                        w.accepted = true;
                                        root.setPipewireVolume(Services.volumePercent + (w.angleDelta.y > 0 ? 2 : -2));
                                    }
                                }

                                // Left Mute Toggle Zone
                                MouseArea {
                                    x: 0; y: 0
                                    width: 36; height: 36
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.toggleMute()
                                }

                                // Right Audio Output Sink Switcher Circle
                                Rectangle {
                                    id: hubSinkCircle
                                    width: 26; height: 26; radius: 13
                                    anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
                                    color: hubSinkBtnMouse.containsMouse ? "#FFFFFF" : "#000000"
                                    opacity: 1.0
                                    border.width: 1
                                    border.color: hubSinkBtnMouse.containsMouse ? "#FFFFFF" : "#28282C"
                                    OpticalGlyph {
                                        anchors.centerIn: parent
                                        width: 12; height: 12
                                        text: "󰓃"
                                        paintedSize: 10.5
                                        color: hubSinkBtnMouse.containsMouse ? "#000000" : "#7DC4E4"
                                    }
                                    MouseArea {
                                        id: hubSinkBtnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.switchAudioOutput()
                                    }
                                }
                            }
                        }

                        // C. Android Material 3 Media Player Card (404x76, radius: 24px, squircle Play/Pause!)
                        Rectangle {
                            width: 404
                            height: 76
                            radius: 24
                            color: "#000000"
                            opacity: 1.0
                            border.width: 1
                            border.color: "#28282C"

                            Item {
                                anchors { fill: parent; leftMargin: 13; rightMargin: 13; topMargin: 13; bottomMargin: 13 }

                                Rectangle {
                                    id: hubArtFrame
                                    width: 50
                                    height: 50
                                    radius: 14
                                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                    color: "#000000"
                                    opacity: 1.0
                                    border.width: 1
                                    border.color: "#28282C"

                                    ClippingRectangle {
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        radius: 13
                                        color: "#000000"
                                        visible: hubArtImg.status === Image.Ready && Services.mediaArtUrl !== ""

                                        Image {
                                            id: hubArtImg
                                            anchors.fill: parent
                                            source: root.toFileUrl(Services.mediaArtUrl)
                                            sourceSize: Qt.size(128, 128)
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            cache: true
                                        }
                                    }

                                    OpticalGlyph {
                                        visible: hubArtImg.status !== Image.Ready || Services.mediaArtUrl === ""
                                        anchors.centerIn: parent
                                        width: 22; height: 22
                                        text: "󰎈"
                                        paintedSize: 18
                                        color: (Services.mediaPlaying || Services.cavaActive) ? "#7DC4E4" : "#8E8E93"
                                    }
                                }

                                Column {
                                    anchors {
                                        left: hubArtFrame.right
                                        leftMargin: 11
                                        right: hubCavaSlot.left
                                        rightMargin: 8
                                        verticalCenter: parent.verticalCenter
                                    }
                                    spacing: 2

                                    Text {
                                        width: parent.width
                                        textFormat: Text.PlainText
                                        text: Services.mediaAvailable ? Services.mediaTitle : (Services.cavaActive ? "System Audio" : "No Media Playing")
                                        color: "#FFFFFF"
                                        font { family: Theme.fontFamily; pixelSize: 12; weight: Font.Bold }
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        width: parent.width
                                        textFormat: Text.PlainText
                                        text: Services.mediaAvailable
                                            ? ((Services.mediaArtist !== "" ? Services.mediaArtist : Services.mediaIdentity) || "Media Player")
                                            : Services.audioSinkDescription
                                        color: "#8E8E93"
                                        font { family: Theme.fontFamily; pixelSize: 10 }
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        width: parent.width
                                        textFormat: Text.PlainText
                                        text: Services.mediaStatusLabel + (Services.mediaIdentity !== "" ? (" · " + Services.mediaIdentity) : "")
                                        color: (Services.mediaPlaying || Services.cavaActive) ? "#7DC4E4" : "#8E8E93"
                                        font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Medium }
                                        elide: Text.ElideRight
                                    }
                                }

                                Item {
                                    id: hubCavaSlot
                                    width: 28
                                    height: 16
                                    anchors {
                                        right: hubTransportRow.left
                                        rightMargin: 10
                                        verticalCenter: parent.verticalCenter
                                    }
                                    MiniCava {
                                        anchors.centerIn: parent
                                    }
                                }

                                Row {
                                    id: hubTransportRow
                                    height: 38
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    spacing: 6

                                    Rectangle {
                                        y: 4
                                        width: 30; height: 30; radius: 15
                                        color: "#000000"
                                        opacity: 1.0
                                        border.width: 1
                                        border.color: hubPrevMouse.containsMouse ? "#3A3A3E" : "#28282C"
                                        OpticalGlyph { anchors.centerIn: parent; width: 13; height: 13; text: "󰒮"; paintedSize: 11; color: "#FFFFFF" }
                                        MouseArea { id: hubPrevMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Services.mediaPrev() }
                                    }

                                    // Signature Android Material 3 Squircle Play/Pause Button (12px squircle playing, 19px circle paused)
                                    Rectangle {
                                        y: 0
                                        width: 38; height: 38
                                        radius: Services.mediaPlaying ? 12 : 19
                                        Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                        color: Services.mediaPlaying ? "#7DC4E4" : "#FFFFFF"
                                        opacity: 1.0
                                        border.width: 1
                                        border.color: Services.mediaPlaying ? "#7DC4E4" : "#FFFFFF"
                                        scale: hubPlayMouse.pressed ? 0.92 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                                        OpticalGlyph {
                                            anchors.centerIn: parent
                                            width: 16; height: 16
                                            text: Services.mediaPlaying ? "󰏤" : "󰐊"
                                            paintedSize: 14
                                            color: "#000000"
                                        }
                                        MouseArea { id: hubPlayMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Services.mediaToggle() }
                                    }

                                    Rectangle {
                                        y: 4
                                        width: 30; height: 30; radius: 15
                                        color: "#000000"
                                        opacity: 1.0
                                        border.width: 1
                                        border.color: hubNextMouse.containsMouse ? "#3A3A3E" : "#28282C"
                                        OpticalGlyph { anchors.centerIn: parent; width: 13; height: 13; text: "󰒭"; paintedSize: 11; color: "#FFFFFF" }
                                        MouseArea { id: hubNextMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Services.mediaNext() }
                                    }
                                }
                            }
                        }

                        // D. Material Stadium Strip for Unicolor Glass Icons (404x32, radius: 16px)
                        Row {
                            width: 404
                            height: 32
                            spacing: 8

                            Rectangle {
                                width: 198
                                height: 32
                                radius: 16
                                color: Services.iconVariant === "blue" ? "#7DC4E4" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: Services.iconVariant === "blue" ? "#7DC4E4" : (hubBlueIconsMouse.containsMouse ? "#3A3A3E" : "#28282C")
                                Text {
                                    anchors.centerIn: parent
                                    textFormat: Text.PlainText
                                    text: "Light-Blue Glass"
                                    color: Services.iconVariant === "blue" ? "#000000" : "#FFFFFF"
                                    font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold }
                                }
                                MouseArea {
                                    id: hubBlueIconsMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.setIconVariant("blue")
                                }
                            }

                            Rectangle {
                                width: 198
                                height: 32
                                radius: 16
                                color: Services.iconVariant === "dark" ? "#FFFFFF" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: Services.iconVariant === "dark" ? "#FFFFFF" : (hubDarkIconsMouse.containsMouse ? "#3A3A3E" : "#28282C")
                                Text {
                                    anchors.centerIn: parent
                                    textFormat: Text.PlainText
                                    text: "Dark & Grey Glass"
                                    color: Services.iconVariant === "dark" ? "#000000" : "#FFFFFF"
                                    font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold }
                                }
                                MouseArea {
                                    id: hubDarkIconsMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.setIconVariant("dark")
                                }
                            }
                        }
                    }

                    // ==============================================================
                    // HUB SUBPAGE 2: WALLPAPERS (294px, Strict Enter-only apply!)
                    // ==============================================================
                    Column {
                        visible: root.hubActiveTab === "walls"
                        width: 404
                        spacing: 7

                        Item {
                            width: 404
                            height: 26
                            Text {
                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                textFormat: Text.PlainText
                                text: Services.wallpaperItems.length > 0
                                    ? ("Wallpapers  ·  " + String(root.wallsSelectedIndex + 1) + "/" + String(Services.wallpaperItems.length))
                                    : "Wallpapers (0)"
                                color: "#FFFFFF"
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: 11
                                    weight: Font.DemiBold
                                    features: ({ "tnum": 1 })
                                }
                            }
                            Rectangle {
                                width: 82; height: 24; radius: 12
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                color: hubRandWallMouse.containsMouse ? "#FFFFFF" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: hubRandWallMouse.containsMouse ? "#FFFFFF" : "#28282C"
                                Text {
                                    anchors.centerIn: parent
                                    textFormat: Text.PlainText
                                    text: "󰒝 Random"
                                    color: hubRandWallMouse.containsMouse ? "#000000" : "#FFFFFF"
                                    font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold }
                                }
                                MouseArea { id: hubRandWallMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.selectRandomWallPreview() }
                            }
                        }

                        GridView {
                            id: hubWallGrid
                            width: 404
                            height: 238
                            cellWidth: 134
                            cellHeight: 76
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: Services.wallpaperItems

                            delegate: Item {
                                id: hubWallCell
                                required property var modelData
                                required property int index
                                readonly property bool isCurrent: Services.currentWallpaper === String(modelData.path || "")
                                readonly property bool isSelected: root.wallsSelectedIndex === index
                                width: 134
                                height: 76

                                Rectangle {
                                    anchors { fill: parent; margins: 3 }
                                    radius: 14
                                    color: "#000000"
                                    opacity: 1.0
                                    border.width: (hubWallCell.isCurrent || hubWallCell.isSelected) ? 2 : 1
                                    border.color: hubWallCell.isCurrent
                                        ? "#7DC4E4"
                                        : (hubWallCell.isSelected ? "#FFFFFF" : (hubWallMouse.containsMouse ? "#3A3A3E" : "#28282C"))

                                    ClippingRectangle {
                                        anchors.fill: parent
                                        anchors.margins: (hubWallCell.isCurrent || hubWallCell.isSelected) ? 2 : 1
                                        radius: 12
                                        color: "#000000"

                                        Image {
                                            id: hubWallThumbImg
                                            property bool useFallback: false
                                            anchors.fill: parent
                                            source: root.toFileUrl(useFallback ? String(hubWallCell.modelData.path || "") : String(hubWallCell.modelData.thumb || hubWallCell.modelData.path || ""))
                                            sourceSize: Qt.size(256, 144)
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            cache: true
                                            onStatusChanged: {
                                                if (status === Image.Error && !useFallback && hubWallCell.modelData.path !== hubWallCell.modelData.thumb) {
                                                    useFallback = true;
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        visible: hubWallCell.isCurrent
                                        anchors { top: parent.top; right: parent.right; margins: 5 }
                                        width: 44; height: 18; radius: 9
                                        color: "#7DC4E4"
                                        opacity: 1.0
                                        border.width: 1
                                        border.color: "#7DC4E4"
                                        Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "Active"; color: "#000000"; font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Bold } }
                                    }

                                    Rectangle {
                                        visible: !hubWallCell.isCurrent && hubWallCell.isSelected
                                        anchors { top: parent.top; right: parent.right; margins: 5 }
                                        width: 50; height: 18; radius: 9
                                        color: "#000000"
                                        opacity: 1.0
                                        border.width: 1
                                        border.color: "#FFFFFF"
                                        Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "↵ Enter"; color: "#FFFFFF"; font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Bold } }
                                    }

                                    // Strict preview-only click: moves highlight & focuses island so Enter applies!
                                    MouseArea {
                                        id: hubWallMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.selectWallIndex(hubWallCell.index);
                                            root.clearThemeInputFocus();
                                        }
                                    }
                                }
                            }

                            WheelHandler {
                                onWheel: function(ev) {
                                    ev.accepted = true;
                                    root.stepWallSelection(ev.angleDelta.y > 0 ? -1 : 1);
                                }
                            }
                        }

                        // Subtle Selected Wallpaper & Enter-to-Apply Hint Footer (16px)
                        Item {
                            width: 404
                            height: 16

                            Text {
                                width: 186
                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                textFormat: Text.PlainText
                                text: {
                                    const items = Services.wallpaperItems || [];
                                    if (root.wallsSelectedIndex >= 0 && root.wallsSelectedIndex < items.length && items[root.wallsSelectedIndex]) {
                                        return String(items[root.wallsSelectedIndex].name || "");
                                    }
                                    return Services.currentWallpaper !== ""
                                        ? String(Services.currentWallpaper.split("/").pop() || "")
                                        : "Select wallpaper";
                                }
                                color: "#FFFFFF"
                                font { family: Theme.fontFamily; pixelSize: 10; weight: Font.Medium }
                                elide: Text.ElideRight
                            }

                            Row {
                                height: 16
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                spacing: 4

                                Text {
                                    height: 16
                                    verticalAlignment: Text.AlignVCenter
                                    textFormat: Text.PlainText
                                    text: "←/→ browse ·"
                                    color: "#8E8E93"
                                    font { family: Theme.fontFamily; pixelSize: 10; features: ({ "tnum": 1 }) }
                                }

                                Text {
                                    height: 16
                                    verticalAlignment: Text.AlignVCenter
                                    textFormat: Text.PlainText
                                    text: "↵ Enter to apply"
                                    color: "#7DC4E4"
                                    font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold; features: ({ "tnum": 1 }) }
                                }
                            }
                        }
                    }

                    // ==============================================================
                    // HUB SUBPAGE 3: THEMES & GLASS ICONS (294px, Enter-only apply!)
                    // ==============================================================
                    Column {
                        visible: root.hubActiveTab === "theme"
                        width: 404
                        spacing: 7

                        Row {
                            width: 404
                            height: 30
                            spacing: 8

                            Rectangle {
                                width: 198
                                height: 30
                                radius: 15
                                color: Services.iconVariant === "blue" ? "#7DC4E4" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: Services.iconVariant === "blue" ? "#7DC4E4" : (hubThemeBlueMouse.containsMouse ? "#3A3A3E" : "#28282C")
                                Text {
                                    anchors.centerIn: parent
                                    textFormat: Text.PlainText
                                    text: "Light-Blue Glass Icons"
                                    color: Services.iconVariant === "blue" ? "#000000" : "#FFFFFF"
                                    font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold }
                                }
                                MouseArea { id: hubThemeBlueMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Services.setIconVariant("blue") }
                            }

                            Rectangle {
                                width: 198
                                height: 30
                                radius: 15
                                color: Services.iconVariant === "dark" ? "#FFFFFF" : "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: Services.iconVariant === "dark" ? "#FFFFFF" : (hubThemeDarkMouse.containsMouse ? "#3A3A3E" : "#28282C")
                                Text {
                                    anchors.centerIn: parent
                                    textFormat: Text.PlainText
                                    text: "Dark & Grey Glass Icons"
                                    color: Services.iconVariant === "dark" ? "#000000" : "#FFFFFF"
                                    font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold }
                                }
                                MouseArea { id: hubThemeDarkMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Services.setIconVariant("dark") }
                            }
                        }

                        // Material Full-Stadium Search Bar
                        Rectangle {
                            width: 404
                            height: 32
                            radius: 16
                            color: "#000000"
                            opacity: 1.0
                            border.width: 1
                            border.color: hubThemeSearchInput.activeFocus ? "#7DC4E4" : "#28282C"

                            Item {
                                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }

                                OpticalGlyph {
                                    id: hubThemeSearchGlyph
                                    width: 13; height: 13
                                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                    text: "󰍉"
                                    paintedSize: 11
                                    color: hubThemeSearchInput.activeFocus ? "#7DC4E4" : "#8E8E93"
                                }

                                TextInput {
                                    id: hubThemeSearchInput
                                    anchors {
                                        left: hubThemeSearchGlyph.right
                                        leftMargin: 8
                                        right: hubThemeCountLabel.left
                                        rightMargin: 8
                                        verticalCenter: parent.verticalCenter
                                    }
                                    color: "#FFFFFF"
                                    selectionColor: "#7DC4E4"
                                    selectedTextColor: "#000000"
                                    clip: true
                                    font { family: Theme.fontFamily; pixelSize: 11 }
                                    text: root.themeSearchQuery
                                    onTextEdited: {
                                        root.themeSearchQuery = text;
                                        root.themeSelectedIndex = 0;
                                        hubThemeList.contentY = 0;
                                        root.syncSelectedThemePreview();
                                    }
                                    Keys.onPressed: function(ev) {
                                        if (ev.key === Qt.Key_Escape) {
                                            ev.accepted = true;
                                            Services.closeIsland();
                                        } else if (ev.key === Qt.Key_Up || (ev.key === Qt.Key_P && (ev.modifiers & Qt.ControlModifier))) {
                                            ev.accepted = true;
                                            root.stepThemeSelection(-1, hubThemeList);
                                        } else if (ev.key === Qt.Key_Down || (ev.key === Qt.Key_N && (ev.modifiers & Qt.ControlModifier))) {
                                            ev.accepted = true;
                                            root.stepThemeSelection(1, hubThemeList);
                                        } else if (ev.key === Qt.Key_PageUp) {
                                            ev.accepted = true;
                                            root.stepThemeSelection(-5, hubThemeList);
                                        } else if (ev.key === Qt.Key_PageDown) {
                                            ev.accepted = true;
                                            root.stepThemeSelection(5, hubThemeList);
                                        } else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                                            ev.accepted = true;
                                            root.applySelectedThemeNow();
                                        }
                                    }

                                    Text {
                                        visible: hubThemeSearchInput.text === ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        textFormat: Text.PlainText
                                        text: "Filter themes…"
                                        color: "#8E8E93"
                                        font { family: Theme.fontFamily; pixelSize: 11 }
                                    }
                                }

                                Text {
                                    id: hubThemeCountLabel
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    textFormat: Text.PlainText
                                    text: root.filteredThemes.length > 0
                                        ? ((root.themeSelectedIndex + 1) + "/" + root.filteredThemes.length)
                                        : "0/0"
                                    color: "#8E8E93"
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: 9
                                        features: ({ "tnum": 1 })
                                    }
                                }
                            }
                        }

                        ListView {
                            id: hubThemeList
                            width: 404
                            height: 195
                            spacing: 4
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: root.filteredThemes

                            delegate: Rectangle {
                                id: hThemeRow
                                required property var modelData
                                required property int index
                                readonly property bool isActive: Services.activeThemeSlug === String(modelData.slug || "") || Theme.themeName === String(modelData.slug || "")
                                readonly property bool isSelected: root.themeSelectedIndex === index
                                readonly property var dots: root.themeDotsFor(modelData)

                                width: 404
                                height: 36
                                radius: 15
                                color: "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: isActive ? "#7DC4E4" : (isSelected ? "#FFFFFF" : (hThemeRowMouse.containsMouse ? "#3A3A3E" : "#28282C"))

                                Item {
                                    anchors { fill: parent; leftMargin: 12; rightMargin: 12 }

                                    Row {
                                        height: 36
                                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                        spacing: 8

                                        Rectangle {
                                            y: 14
                                            width: 8; height: 8; radius: 4
                                            color: hThemeRow.isActive ? "#7DC4E4" : (hThemeRow.isSelected ? "#FFFFFF" : String(hThemeRow.modelData.accent || "#8E8E93"))
                                            opacity: 1.0
                                        }

                                        Text {
                                            width: 192
                                            height: 36
                                            verticalAlignment: Text.AlignVCenter
                                            textFormat: Text.PlainText
                                            text: String(hThemeRow.modelData.displayName || hThemeRow.modelData.slug || "")
                                            color: hThemeRow.isActive ? "#7DC4E4" : "#FFFFFF"
                                            font {
                                                family: Theme.fontFamily
                                                pixelSize: 11
                                                weight: (hThemeRow.isActive || hThemeRow.isSelected) ? Font.Bold : Font.Medium
                                            }
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Row {
                                        height: 36
                                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                        spacing: 6

                                        Row {
                                            height: 36
                                            spacing: 4

                                            Repeater {
                                                model: hThemeRow.dots
                                                delegate: Rectangle {
                                                    id: hDot
                                                    required property var modelData
                                                    y: 14
                                                    width: 8; height: 8; radius: 4
                                                    color: String(hDot.modelData || "#8E8E93")
                                                    opacity: 1.0
                                                    border.width: 1
                                                    border.color: "#28282C"
                                                }
                                            }
                                        }

                                        Rectangle {
                                            visible: hThemeRow.isActive
                                            y: 8
                                            width: 48
                                            height: 20
                                            radius: 10
                                            color: "#7DC4E4"
                                            opacity: 1.0
                                            border.width: 1
                                            border.color: "#7DC4E4"
                                            Text {
                                                anchors.centerIn: parent
                                                textFormat: Text.PlainText
                                                text: "Active"
                                                color: "#000000"
                                                font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Bold }
                                            }
                                        }

                                        Rectangle {
                                            visible: !hThemeRow.isActive && hThemeRow.isSelected
                                            y: 8
                                            width: 56
                                            height: 20
                                            radius: 10
                                            color: hThemeApplyMouse.containsMouse ? "#FFFFFF" : "#000000"
                                            opacity: 1.0
                                            border.width: 1
                                            border.color: "#FFFFFF"
                                            Text {
                                                anchors.centerIn: parent
                                                textFormat: Text.PlainText
                                                text: "Apply ↵"
                                                color: hThemeApplyMouse.containsMouse ? "#000000" : "#FFFFFF"
                                                font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Bold }
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: hThemeRowMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.themeSelectedIndex = hThemeRow.index;
                                        root.syncSelectedThemePreview();
                                        hubThemeSearchInput.forceActiveFocus();
                                    }
                                    onDoubleClicked: {
                                        root.themeSelectedIndex = hThemeRow.index;
                                        root.syncSelectedThemePreview();
                                        root.applySelectedThemeNow();
                                    }
                                }

                                MouseArea {
                                    id: hThemeApplyMouse
                                    visible: !hThemeRow.isActive && hThemeRow.isSelected
                                    enabled: visible
                                    z: 2
                                    width: 56
                                    height: 20
                                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.themeSelectedIndex = hThemeRow.index;
                                        root.syncSelectedThemePreview();
                                        root.applySelectedThemeNow();
                                    }
                                }
                            }

                            Text {
                                visible: hubThemeList.count === 0
                                anchors.centerIn: parent
                                textFormat: Text.PlainText
                                text: "No matching themes"
                                color: "#8E8E93"
                                font { family: Theme.fontFamily; pixelSize: 10 }
                            }
                        }

                        // Subtle Active Theme & Enter-to-Apply Hint Footer (16px)
                        Item {
                            width: 404
                            height: 16

                            Text {
                                width: 196
                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                textFormat: Text.PlainText
                                text: "Active: " + Theme.displayName
                                color: "#8E8E93"
                                font { family: Theme.fontFamily; pixelSize: 10; weight: Font.Medium }
                                elide: Text.ElideRight
                            }

                            Row {
                                height: 16
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                spacing: 4

                                Text {
                                    height: 16
                                    verticalAlignment: Text.AlignVCenter
                                    textFormat: Text.PlainText
                                    text: "↑/↓ browse  ·"
                                    color: "#8E8E93"
                                    font { family: Theme.fontFamily; pixelSize: 10; features: ({ "tnum": 1 }) }
                                }

                                Text {
                                    height: 16
                                    verticalAlignment: Text.AlignVCenter
                                    textFormat: Text.PlainText
                                    text: "↵ Enter to apply"
                                    color: "#7DC4E4"
                                    font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold; features: ({ "tnum": 1 }) }
                                }
                            }
                        }
                    }

                    // ==============================================================
                    // HUB SUBPAGE 4: WI-FI / INTERNET (294px)
                    // ==============================================================
                    Column {
                        visible: root.hubActiveTab === "wifi"
                        width: 404
                        spacing: 8

                        Item {
                            width: 404
                            height: 28

                            Row {
                                height: 28
                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                spacing: 8

                                Rectangle {
                                    y: 2
                                    width: 54; height: 24; radius: 12
                                    color: Services.wifiEnabled ? "#7DC4E4" : "#000000"
                                    opacity: 1.0
                                    border.width: 1
                                    border.color: Services.wifiEnabled ? "#7DC4E4" : "#28282C"
                                    Text {
                                        anchors.centerIn: parent
                                        textFormat: Text.PlainText
                                        text: Services.wifiEnabled ? "ON" : "OFF"
                                        color: Services.wifiEnabled ? "#000000" : "#8E8E93"
                                        font { family: Theme.fontFamily; pixelSize: 10; weight: Font.Bold }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Services.toggleWifiRadio() }
                                }

                                Text {
                                    width: 210
                                    height: 28
                                    verticalAlignment: Text.AlignVCenter
                                    textFormat: Text.PlainText
                                    text: Services.wifiStatusMessage !== ""
                                        ? Services.wifiStatusMessage
                                        : (Services.netConnected && Services.netType === "wifi"
                                            ? (Services.netSsid + (Services.netIp !== "" ? (" · " + Services.netIp) : ""))
                                            : (Services.wifiEnabled ? "Select a network" : "Wi-Fi radio disabled"))
                                    color: Services.wifiStatusMessage !== "" ? "#7DC4E4" : "#8E8E93"
                                    font { family: Theme.fontFamily; pixelSize: 10; features: ({ "tnum": 1 }) }
                                    elide: Text.ElideRight
                                }
                            }

                            Row {
                                height: 28
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                spacing: 6

                                Rectangle {
                                    y: 2
                                    width: 58; height: 24; radius: 12
                                    color: Services.wifiScanning ? "#FFFFFF" : "#000000"
                                    opacity: 1.0
                                    border.width: 1
                                    border.color: Services.wifiScanning ? "#FFFFFF" : (hubScanWifiMouse.containsMouse ? "#3A3A3E" : "#28282C")
                                    Text {
                                        anchors.centerIn: parent
                                        textFormat: Text.PlainText
                                        text: Services.wifiScanning ? "…" : "Scan"
                                        color: Services.wifiScanning ? "#000000" : "#FFFFFF"
                                        font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold }
                                    }
                                    MouseArea { id: hubScanWifiMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Services.refreshWifiScan(true) }
                                }

                                Rectangle {
                                    y: 2
                                    width: 58; height: 24; radius: 12
                                    color: hubWifiEdMouse.containsMouse ? "#7DC4E4" : "#000000"
                                    opacity: 1.0
                                    border.width: 1
                                    border.color: hubWifiEdMouse.containsMouse ? "#7DC4E4" : "#28282C"
                                    Text {
                                        anchors.centerIn: parent
                                        textFormat: Text.PlainText
                                        text: "Setup"
                                        color: hubWifiEdMouse.containsMouse ? "#000000" : "#7DC4E4"
                                        font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold }
                                    }
                                    MouseArea {
                                        id: hubWifiEdMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { Services.closeIsland(); Services.openWifiAuthEditor(); }
                                    }
                                }
                            }
                        }

                        // Optional Inline Wi-Fi Passphrase Stadium Bar inside Hub
                        Rectangle {
                            id: hubWifiPassBar
                            visible: Services.wifiPasswordSsid !== ""
                            width: 404
                            height: 34
                            radius: 17
                            color: "#000000"
                            opacity: 1.0
                            border.width: 1
                            border.color: "#7DC4E4"

                            Item {
                                anchors { fill: parent; leftMargin: 12; rightMargin: 6 }

                                OpticalGlyph {
                                    id: hWifiLockGlyph
                                    width: 13; height: 13
                                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                    text: "󰌾"
                                    paintedSize: 11
                                    color: "#7DC4E4"
                                }

                                TextInput {
                                    id: hubWifiPassInput
                                    anchors {
                                        left: hWifiLockGlyph.right
                                        leftMargin: 8
                                        right: hWifiPassBtns.left
                                        rightMargin: 6
                                        verticalCenter: parent.verticalCenter
                                    }
                                    color: "#FFFFFF"
                                    selectionColor: "#7DC4E4"
                                    selectedTextColor: "#000000"
                                    echoMode: TextInput.Password
                                    clip: true
                                    font { family: Theme.fontFamily; pixelSize: 10 }
                                    Keys.onPressed: function(ev) {
                                        if (ev.key === Qt.Key_Escape) {
                                            ev.accepted = true;
                                            hubWifiPassInput.text = "";
                                            Services.cancelWifiPassword();
                                            root.clearThemeInputFocus();
                                        } else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                                            ev.accepted = true;
                                            if (hubWifiPassInput.text !== "") {
                                                Services.connectWifi(Services.wifiPasswordSsid, hubWifiPassInput.text);
                                            }
                                        }
                                    }

                                    Text {
                                        visible: hubWifiPassInput.text === ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                        text: "Enter passphrase for " + Services.wifiPasswordSsid + "…"
                                        color: "#8E8E93"
                                        font { family: Theme.fontFamily; pixelSize: 10 }
                                    }
                                }

                                Row {
                                    id: hWifiPassBtns
                                    height: 22
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    spacing: 4

                                    Rectangle {
                                        width: 48; height: 22; radius: 11
                                        color: "#7DC4E4"
                                        opacity: 1.0
                                        border.width: 1
                                        border.color: "#7DC4E4"
                                        Text {
                                            anchors.centerIn: parent
                                            textFormat: Text.PlainText
                                            text: Services.wifiConnectingSsid !== "" ? "…" : "Join"
                                            color: "#000000"
                                            font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Bold }
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (hubWifiPassInput.text !== "") {
                                                    Services.connectWifi(Services.wifiPasswordSsid, hubWifiPassInput.text);
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        width: 22; height: 22; radius: 11
                                        color: hWifiPassCancelMouse.containsMouse ? "#FFFFFF" : "#000000"
                                        opacity: 1.0
                                        border.width: 1
                                        border.color: hWifiPassCancelMouse.containsMouse ? "#FFFFFF" : "#28282C"
                                        Text {
                                            anchors.centerIn: parent
                                            textFormat: Text.PlainText
                                            text: "×"
                                            color: hWifiPassCancelMouse.containsMouse ? "#000000" : "#8E8E93"
                                            font { family: Theme.fontFamily; pixelSize: 11; weight: Font.Bold }
                                        }
                                        MouseArea {
                                            id: hWifiPassCancelMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                hubWifiPassInput.text = "";
                                                Services.cancelWifiPassword();
                                                root.clearThemeInputFocus();
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        ListView {
                            id: hubWifiList
                            width: 404
                            height: hubWifiPassBar.visible ? 216 : 258
                            spacing: 4
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: Services.wifiNetworks

                            delegate: Rectangle {
                                id: hWifiRow
                                required property var modelData
                                width: 404
                                height: 38
                                radius: 16
                                color: "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: modelData.inUse ? "#7DC4E4" : (hWifiRowMouse.containsMouse ? "#3A3A3E" : "#28282C")

                                Item {
                                    anchors { fill: parent; leftMargin: 12; rightMargin: 10 }

                                    OpticalGlyph {
                                        id: hWifiIcon
                                        width: 15; height: 15
                                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                        text: hWifiRow.modelData.signal >= 65 ? "󰤨" : (hWifiRow.modelData.signal >= 40 ? "󰤥" : "󰤢")
                                        paintedSize: 13
                                        color: hWifiRow.modelData.inUse ? "#7DC4E4" : "#FFFFFF"
                                    }

                                    Text {
                                        anchors {
                                            left: hWifiIcon.right
                                            leftMargin: 9
                                            right: hWifiPct.left
                                            rightMargin: 8
                                            verticalCenter: parent.verticalCenter
                                        }
                                        textFormat: Text.PlainText
                                        text: String(hWifiRow.modelData.ssid || "")
                                        color: "#FFFFFF"
                                        font { family: Theme.fontFamily; pixelSize: 11; weight: hWifiRow.modelData.inUse ? Font.DemiBold : Font.Normal }
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        id: hWifiPct
                                        width: 46
                                        horizontalAlignment: Text.AlignRight
                                        anchors { right: hWifiPill.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                        textFormat: Text.PlainText
                                        text: (hWifiRow.modelData.secured ? "󰌾 " : "") + String(hWifiRow.modelData.signal) + "%"
                                        color: "#8E8E93"
                                        font { family: Theme.fontFamily; pixelSize: 9; features: ({ "tnum": 1 }) }
                                    }

                                    Rectangle {
                                        id: hWifiPill
                                        width: 58; height: 22; radius: 11
                                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                        color: hWifiRow.modelData.inUse ? "#7DC4E4" : (hWifiRowMouse.containsMouse ? "#FFFFFF" : "#000000")
                                        opacity: 1.0
                                        border.width: 1
                                        border.color: hWifiRow.modelData.inUse ? "#7DC4E4" : "#28282C"
                                        Text {
                                            anchors.centerIn: parent
                                            textFormat: Text.PlainText
                                            text: Services.wifiConnectingSsid === String(hWifiRow.modelData.ssid || "")
                                                ? "…"
                                                : (hWifiRow.modelData.inUse ? "Active" : "Join")
                                            color: (hWifiRow.modelData.inUse || hWifiRowMouse.containsMouse) ? "#000000" : "#FFFFFF"
                                            font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Bold }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: hWifiRowMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (!hWifiRow.modelData.inUse) Services.connectWifi(String(hWifiRow.modelData.ssid || ""), "")
                                }
                            }

                            Text {
                                visible: hubWifiList.count === 0
                                anchors.centerIn: parent
                                textFormat: Text.PlainText
                                text: !Services.wifiEnabled ? "Wi-Fi is turned off" : (Services.wifiScanning ? "Scanning nearby networks…" : "No Wi-Fi networks found")
                                color: "#8E8E93"
                                font { family: Theme.fontFamily; pixelSize: 11 }
                            }
                        }
                    }

                    // ==============================================================
                    // HUB SUBPAGE 5: BLUETOOTH (294px)
                    // ==============================================================
                    Column {
                        visible: root.hubActiveTab === "bt"
                        width: 404
                        spacing: 8

                        Item {
                            width: 404
                            height: 28

                            Row {
                                height: 28
                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                spacing: 8

                                Rectangle {
                                    y: 2
                                    width: 54; height: 24; radius: 12
                                    color: Services.btEnabled ? "#7DC4E4" : "#000000"
                                    opacity: 1.0
                                    border.width: 1
                                    border.color: Services.btEnabled ? "#7DC4E4" : "#28282C"
                                    Text {
                                        anchors.centerIn: parent
                                        textFormat: Text.PlainText
                                        text: Services.btEnabled ? "ON" : "OFF"
                                        color: Services.btEnabled ? "#000000" : "#8E8E93"
                                        font { family: Theme.fontFamily; pixelSize: 10; weight: Font.Bold }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Services.toggleBluetoothPower() }
                                }

                                Text {
                                    width: 208
                                    height: 28
                                    verticalAlignment: Text.AlignVCenter
                                    textFormat: Text.PlainText
                                    text: Services.btPrimaryDeviceLabel
                                    color: (Services.btScanning || Services.btBusyMac !== "" || Services.btKeyMissingMac !== "") ? "#7DC4E4" : "#8E8E93"
                                    font { family: Theme.fontFamily; pixelSize: 10; features: ({ "tnum": 1 }) }
                                    elide: Text.ElideRight
                                }
                            }

                            Row {
                                height: 28
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                spacing: 6

                                Rectangle {
                                    y: 2
                                    width: 60; height: 24; radius: 12
                                    color: Services.btScanning ? "#FFFFFF" : "#000000"
                                    opacity: 1.0
                                    border.width: 1
                                    border.color: Services.btScanning ? "#FFFFFF" : (hubBtScanMouse.containsMouse ? "#3A3A3E" : "#28282C")
                                    Text {
                                        anchors.centerIn: parent
                                        textFormat: Text.PlainText
                                        text: Services.btScanning ? "Stop" : "Scan"
                                        color: Services.btScanning ? "#000000" : "#FFFFFF"
                                        font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold }
                                    }
                                    MouseArea { id: hubBtScanMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Services.btToggleScan() }
                                }

                                Rectangle {
                                    y: 2
                                    width: 54; height: 24; radius: 12
                                    color: hubBtTuiMouse.containsMouse ? "#7DC4E4" : "#000000"
                                    opacity: 1.0
                                    border.width: 1
                                    border.color: hubBtTuiMouse.containsMouse ? "#7DC4E4" : "#28282C"
                                    Text {
                                        anchors.centerIn: parent
                                        textFormat: Text.PlainText
                                        text: "TUI"
                                        color: hubBtTuiMouse.containsMouse ? "#000000" : "#7DC4E4"
                                        font { family: Theme.fontFamily; pixelSize: 10; weight: Font.DemiBold }
                                    }
                                    MouseArea {
                                        id: hubBtTuiMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { Services.closeIsland(); Services.openBluetoothTui(); }
                                    }
                                }
                            }
                        }

                        // Bluetooth Status / br-connection-key-missing Banner in Hub
                        Rectangle {
                            id: hubBtBanner
                            visible: Services.btStatusMessage !== ""
                            width: 404
                            height: 32
                            radius: 16
                            color: "#000000"
                            opacity: 1.0
                            border.width: 1
                            border.color: Services.btKeyMissingMac !== "" ? "#7DC4E4" : "#3A3A3E"

                            Item {
                                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }

                                OpticalGlyph {
                                    id: hBtBannerGlyph
                                    width: 14; height: 14
                                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                    text: Services.btKeyMissingMac !== "" ? "󰂲" : ""
                                    paintedSize: 12
                                    color: "#7DC4E4"
                                }

                                Text {
                                    anchors {
                                        left: hBtBannerGlyph.right
                                        leftMargin: 8
                                        right: parent.right
                                        verticalCenter: parent.verticalCenter
                                    }
                                    textFormat: Text.PlainText
                                    text: Services.btStatusMessage
                                    color: Services.btKeyMissingMac !== "" ? "#FFFFFF" : "#7DC4E4"
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: 10
                                        weight: Services.btKeyMissingMac !== "" ? Font.DemiBold : Font.Medium
                                    }
                                }
                            }
                        }

                        ListView {
                            id: hubBtList
                            width: 404
                            height: hubBtBanner.visible ? 218 : 258
                            spacing: 4
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: Services.btDevices

                            delegate: Rectangle {
                                id: hBtRow
                                required property var modelData
                                readonly property string devMac: String(modelData.mac || modelData.address || "")
                                readonly property bool isConn: Boolean(modelData.connected)
                                readonly property bool isPaired: Boolean(modelData.paired)
                                readonly property bool isKeyMissing: devMac !== "" && devMac === Services.btKeyMissingMac
                                readonly property bool isBusy: devMac !== "" && devMac === Services.btBusyMac
                                readonly property int batPct: (typeof modelData.battery === "number" && modelData.battery >= 0) ? modelData.battery : -1

                                width: 404
                                height: 38
                                radius: 16
                                color: "#000000"
                                opacity: 1.0
                                border.width: 1
                                border.color: (isConn || isKeyMissing) ? "#7DC4E4" : (hBtRowMouse.containsMouse ? "#3A3A3E" : "#28282C")

                                MouseArea {
                                    id: hBtRowMouse
                                    z: 0
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.btToggleDevice(hBtRow.devMac)
                                }

                                Item {
                                    z: 1
                                    anchors { fill: parent; leftMargin: 12; rightMargin: 9 }

                                    OpticalGlyph {
                                        id: hBtIcon
                                        width: 15; height: 15
                                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                        text: String(hBtRow.modelData.glyph || (hBtRow.isConn ? "󰂱" : ""))
                                        paintedSize: 13
                                        color: (hBtRow.isConn || hBtRow.isKeyMissing) ? "#7DC4E4" : (hBtRow.isPaired ? "#FFFFFF" : "#8E8E93")
                                    }

                                    Text {
                                        anchors {
                                            left: hBtIcon.right
                                            leftMargin: 9
                                            right: hBtRightControls.left
                                            rightMargin: 8
                                            verticalCenter: parent.verticalCenter
                                        }
                                        textFormat: Text.PlainText
                                        text: String(hBtRow.modelData.name || hBtRow.devMac || "Device")
                                        color: "#FFFFFF"
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: 11
                                            weight: (hBtRow.isConn || hBtRow.isKeyMissing) ? Font.DemiBold : Font.Normal
                                        }
                                        elide: Text.ElideRight
                                    }

                                    Row {
                                        id: hBtRightControls
                                        height: 22
                                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                        spacing: 5

                                        Text {
                                            visible: !hBtRow.isKeyMissing
                                            height: 22
                                            verticalAlignment: Text.AlignVCenter
                                            textFormat: Text.PlainText
                                            text: hBtRow.isBusy
                                                ? "…"
                                                : (hBtRow.batPct >= 0
                                                    ? (String(hBtRow.batPct) + "%")
                                                    : (hBtRow.isPaired ? (hBtRow.isConn ? "" : "Paired") : "New"))
                                            color: (hBtRow.isBusy || !hBtRow.isPaired) ? "#7DC4E4" : "#8E8E93"
                                            font { family: Theme.fontFamily; pixelSize: 9; features: ({ "tnum": 1 }) }
                                        }

                                        // State 1: br-connection-key-missing -> [Re-pair] (#7DC4E4) + [Forget]
                                        Rectangle {
                                            visible: hBtRow.isKeyMissing
                                            width: 60; height: 22; radius: 11
                                            color: "#7DC4E4"
                                            opacity: 1.0
                                            border.width: 1
                                            border.color: "#7DC4E4"
                                            Text {
                                                anchors.centerIn: parent
                                                textFormat: Text.PlainText
                                                text: hBtRow.isBusy ? "…" : "Re-pair"
                                                color: "#000000"
                                                font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Bold }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Services.btRepairDevice(hBtRow.devMac)
                                            }
                                        }

                                        Rectangle {
                                            visible: hBtRow.isKeyMissing
                                            width: 50; height: 22; radius: 11
                                            color: hBtKeyForgetMouse.containsMouse ? "#FFFFFF" : "#000000"
                                            opacity: 1.0
                                            border.width: 1
                                            border.color: hBtKeyForgetMouse.containsMouse ? "#FFFFFF" : "#3A3A3E"
                                            Text {
                                                anchors.centerIn: parent
                                                textFormat: Text.PlainText
                                                text: "Forget"
                                                color: hBtKeyForgetMouse.containsMouse ? "#000000" : "#8E8E93"
                                                font { family: Theme.fontFamily; pixelSize: 9; weight: Font.DemiBold }
                                            }
                                            MouseArea {
                                                id: hBtKeyForgetMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Services.btForget(hBtRow.devMac)
                                            }
                                        }

                                        // State 2: Paired -> [Disconnect / Connect] + [×] (Forget/Unpair)
                                        Rectangle {
                                            visible: !hBtRow.isKeyMissing && hBtRow.isPaired
                                            width: hBtRow.isConn ? 68 : 58
                                            height: 22
                                            radius: 11
                                            color: hBtRow.isConn ? "#7DC4E4" : ((hBtConnMouse.containsMouse || hBtRowMouse.containsMouse) ? "#FFFFFF" : "#000000")
                                            opacity: 1.0
                                            border.width: 1
                                            border.color: hBtRow.isConn ? "#7DC4E4" : "#28282C"
                                            Text {
                                                anchors.centerIn: parent
                                                textFormat: Text.PlainText
                                                text: hBtRow.isBusy ? "…" : (hBtRow.isConn ? "Disconnect" : "Connect")
                                                color: (hBtRow.isConn || hBtConnMouse.containsMouse || hBtRowMouse.containsMouse) ? "#000000" : "#FFFFFF"
                                                font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Bold }
                                            }
                                            MouseArea {
                                                id: hBtConnMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Services.btToggleDevice(hBtRow.devMac)
                                            }
                                        }

                                        Rectangle {
                                            visible: !hBtRow.isKeyMissing && hBtRow.isPaired
                                            width: 22; height: 22; radius: 11
                                            color: hBtForgetXMouse.containsMouse ? "#FFFFFF" : "#000000"
                                            opacity: 1.0
                                            border.width: 1
                                            border.color: hBtForgetXMouse.containsMouse ? "#FFFFFF" : "#28282C"
                                            Text {
                                                anchors.centerIn: parent
                                                textFormat: Text.PlainText
                                                text: "×"
                                                color: hBtForgetXMouse.containsMouse ? "#000000" : "#8E8E93"
                                                font { family: Theme.fontFamily; pixelSize: 11; weight: Font.Bold }
                                            }
                                            MouseArea {
                                                id: hBtForgetXMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Services.btForget(hBtRow.devMac)
                                            }
                                        }

                                        // State 3: Unpaired (discovered during scan) -> [Pair]
                                        Rectangle {
                                            visible: !hBtRow.isKeyMissing && !hBtRow.isPaired
                                            width: 52; height: 22; radius: 11
                                            color: (hBtPairMouse.containsMouse || hBtRowMouse.containsMouse) ? "#7DC4E4" : "#000000"
                                            opacity: 1.0
                                            border.width: 1
                                            border.color: "#7DC4E4"
                                            Text {
                                                anchors.centerIn: parent
                                                textFormat: Text.PlainText
                                                text: hBtRow.isBusy ? "…" : "Pair"
                                                color: (hBtPairMouse.containsMouse || hBtRowMouse.containsMouse) ? "#000000" : "#7DC4E4"
                                                font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Bold }
                                            }
                                            MouseArea {
                                                id: hBtPairMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Services.btConnectOrPair(hBtRow.devMac)
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: hubBtList.count === 0
                                anchors.centerIn: parent
                                textFormat: Text.PlainText
                                text: !Services.btAvailable
                                    ? "No Bluetooth adapter detected"
                                    : (!Services.btEnabled ? "Bluetooth is turned off" : (Services.btScanning ? "Scanning for nearby devices…" : "No paired devices — click Scan"))
                                color: "#8E8E93"
                                font { family: Theme.fontFamily; pixelSize: 11 }
                            }
                        }
                    }
                }
            }
        }
    }
}
// qmllint enable uncreatable-type
