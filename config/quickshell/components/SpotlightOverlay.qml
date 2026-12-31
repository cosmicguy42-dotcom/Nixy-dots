pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."

// qmllint disable uncreatable-type
PanelWindow {
    id: root
    readonly property bool open: Services.spotlightVisible
    readonly property string homeDir: String(Quickshell.env("HOME") || "")
    readonly property string userName: String(Quickshell.env("USER") || "mwx")

    visible: root.open
    color: "transparent"

    WlrLayershell.namespace: "maxy-spotlight"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    anchors { top: true; bottom: true; left: true; right: true }

    property string queryText: ""
    property int selectedIndex: 0

    // Active Maxy frosted glass icon theme ("Maxy-Mono-Blue" | "Maxy-Mono-Dark")
    property string _fileIconTheme: "Maxy-Mono-Blue"
    property string _lastServiceVariant: Services.iconVariant
    readonly property string activeIconTheme: {
        if (Services.iconVariant === "dark") return "Maxy-Mono-Dark";
        if (Services.iconVariant === "blue" && root._fileIconTheme !== "Maxy-Mono-Dark") return "Maxy-Mono-Blue";
        return root._fileIconTheme || "Maxy-Mono-Blue";
    }
    readonly property bool isDarkIconTheme: root.activeIconTheme === "Maxy-Mono-Dark"

    FileView {
        id: iconThemeFile
        path: root.homeDir + "/.local/state/omarchy/icon-theme"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const t = iconThemeFile.text().trim();
            if (t === "Maxy-Mono-Dark" || t.toLowerCase().indexOf("dark") !== -1) {
                root._fileIconTheme = "Maxy-Mono-Dark";
            } else if (t === "Maxy-Mono-Blue" || t.toLowerCase().indexOf("blue") !== -1) {
                root._fileIconTheme = "Maxy-Mono-Blue";
            } else if (t !== "") {
                root._fileIconTheme = t;
            }
        }
    }

    Connections {
        target: Services
        function onIconVariantChanged() {
            root._lastServiceVariant = Services.iconVariant;
            root._fileIconTheme = Services.iconVariant === "dark" ? "Maxy-Mono-Dark" : "Maxy-Mono-Blue";
            iconReloadTimer.restart();
        }
    }
    Timer {
        id: iconReloadTimer
        interval: 220
        repeat: false
        onTriggered: {
            iconThemeFile.reload();
            root.rebuildLocalIconIndex();
        }
    }

    // Fast deduplicated PNG + SVG icon lookup maps across XDG_DATA_DIRS & NixOS icon roots
    property var _bluePngMap: ({})
    property var _blueSvgMap: ({})
    property var _darkPngMap: ({})
    property var _darkSvgMap: ({})
    property int _iconIndexRev: 0

    Process {
        id: localIconIndexProc
        command: [
            "sh", "-c",
            "IFS=:; " +
            "roots=\"$HOME/.local/share/icons\"; " +
            "for xd in ${XDG_DATA_DIRS:-}; do [ -n \"$xd\" ] && roots=\"$roots:$xd/icons\"; done; " +
            "roots=\"$roots:/etc/profiles/per-user/${USER:-" + root.userName + "}/share/icons:$HOME/.nix-profile/share/icons:/run/current-system/sw/share/icons\"; " +
            "seen_dirs=\":\"; " +
            "for th in Maxy-Mono-Blue Maxy-Mono-Dark; do " +
            "  for r in $roots; do " +
            "    d=\"$r/$th\"; " +
            "    [ -d \"$d\" ] || continue; " +
            "    rp=$(readlink -f \"$d\" 2>/dev/null || printf '%s' \"$d\"); " +
            "    case \"$seen_dirs\" in *\":$th=$rp:\"*) continue ;; esac; " +
            "    seen_dirs=\"${seen_dirs}$th=$rp:\"; " +
            "    for sub in " +
            "      128x128/apps apps/128 64x64/apps apps/64 apps/256 48x48/apps 32x32/apps " +
            "      128x128/preferences 64x64/preferences 128x128/categories 128x128/places 128x128/devices " +
            "      apps/scalable scalable/apps apps/32 " +
            "      preferences/scalable preferences/32 categories/scalable categories/32 " +
            "      places/scalable places/32 devices/scalable devices/22 status/scalable status/22; do " +
            "      sd=\"$d/$sub\"; " +
            "      [ -d \"$sd\" ] || continue; " +
            "      for f in \"$sd\"/*.png \"$sd\"/*.svg; do " +
            "        [ -f \"$f\" ] || continue; " +
            "        printf '%s\\t%s\\n' \"$th\" \"$f\"; " +
            "      done; " +
            "    done; " +
            "  done; " +
            "done | awk -F'\\t' '{" +
            "  th = $1; p = $2; " +
            "  n = p; sub(/^.*\\//, \"\", n); " +
            "  ext = (n ~ /\\.png$/) ? \"png\" : \"svg\"; " +
            "  sub(/\\.(png|svg)$/, \"\", n); " +
            "  k = th SUBSEP ext SUBSEP n; " +
            "  if (!(k in seen)) { seen[k] = 1; printf \"%s\\t%s\\t%s\\t%s\\n\", th, ext, n, p; }" +
            "}'"
        ]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const bPng = {}, bSvg = {}, dPng = {}, dSvg = {};
                const lines = this.text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const ln = lines[i];
                    if (!ln) continue;
                    const t1 = ln.indexOf("\t");
                    if (t1 < 0) continue;
                    const t2 = ln.indexOf("\t", t1 + 1);
                    if (t2 < 0) continue;
                    const t3 = ln.indexOf("\t", t2 + 1);
                    if (t3 < 0) continue;
                    const th = ln.slice(0, t1);
                    const ext = ln.slice(t1 + 1, t2);
                    const name = ln.slice(t2 + 1, t3);
                    const full = "file://" + ln.slice(t3 + 1);
                    const lower = name.toLowerCase();
                    if (th === "Maxy-Mono-Dark") {
                        if (ext === "png") {
                            if (!dPng[name]) dPng[name] = full;
                            if (!dPng[lower]) dPng[lower] = full;
                        } else {
                            if (!dSvg[name]) dSvg[name] = full;
                            if (!dSvg[lower]) dSvg[lower] = full;
                        }
                    } else {
                        if (ext === "png") {
                            if (!bPng[name]) bPng[name] = full;
                            if (!bPng[lower]) bPng[lower] = full;
                        } else {
                            if (!bSvg[name]) bSvg[name] = full;
                            if (!bSvg[lower]) bSvg[lower] = full;
                        }
                    }
                }
                root._bluePngMap = bPng;
                root._blueSvgMap = bSvg;
                root._darkPngMap = dPng;
                root._darkSvgMap = dSvg;
                root._iconIndexRev = root._iconIndexRev + 1;
            }
        }
    }

    function rebuildLocalIconIndex() {
        if (!localIconIndexProc.running) {
            localIconIndexProc.running = true;
        }
    }

    function _ensureUrlScheme(pathOrUrl) {
        const s = String(pathOrUrl || "").trim();
        if (!s) return "";
        if (s.indexOf("file://") === 0 || s.indexOf("image://") === 0 || s.indexOf("qrc:") === 0) return s;
        if (s[0] === "/") return "file://" + s;
        return s;
    }

    function _iconCandidates(iconName, appId) {
        const out = [];
        const add = function(v) {
            const s = String(v || "").trim();
            if (s && out.indexOf(s) === -1) out.push(s);
        };
        const raw = String(iconName || "").trim();
        if (raw) {
            add(raw);
            const base = raw.indexOf("/") !== -1
                ? raw.split("/").pop().replace(/\.(svg|png|xpm)$/i, "")
                : raw.replace(/\.(svg|png|xpm)$/i, "");
            add(base);
            add(base.toLowerCase());
            if (base.indexOf(".") !== -1) {
                const tail = base.split(".").pop();
                add(tail);
                add(tail.toLowerCase());
            }
            const stripped = base.replace(/(-client|-desktop|-bin|_48x48|-color_48x48)$/i, "");
            if (stripped !== base) {
                add(stripped);
                add(stripped.toLowerCase());
            }
        }
        const idRaw = String(appId || "").trim().replace(/\.desktop$/i, "");
        if (idRaw) {
            add(idRaw);
            add(idRaw.toLowerCase());
            if (idRaw.indexOf(".") !== -1) {
                const idTail = idRaw.split(".").pop();
                add(idTail);
                add(idTail.toLowerCase());
            }
        }
        return out;
    }

    // Bullet-proof icon resolver:
    // 1. Active Maxy theme crisp 128x128 / 64x64 RGBA frosted glass PNG (file://)
    // 2. Active Maxy theme scalable SVG (file://)
    // 3. Secondary Maxy theme PNG / SVG (file://)
    // 4. Direct filesystem path -> file:// URL, Services.resolveAppIcon, or Quickshell.iconPath
    function resolveIconSource(iconName, appId) {
        void root._iconIndexRev;
        const themeName = root.activeIconTheme;
        const priPng = themeName === "Maxy-Mono-Dark" ? root._darkPngMap : root._bluePngMap;
        const priSvg = themeName === "Maxy-Mono-Dark" ? root._darkSvgMap : root._blueSvgMap;
        const secPng = themeName === "Maxy-Mono-Dark" ? root._bluePngMap : root._darkPngMap;
        const secSvg = themeName === "Maxy-Mono-Dark" ? root._blueSvgMap : root._darkSvgMap;

        const cands = root._iconCandidates(iconName, appId);
        for (let i = 0; i < cands.length; i++) {
            if (priPng[cands[i]]) return priPng[cands[i]];
        }
        for (let i = 0; i < cands.length; i++) {
            if (priSvg[cands[i]]) return priSvg[cands[i]];
        }
        for (let i = 0; i < cands.length; i++) {
            if (secPng[cands[i]]) return secPng[cands[i]];
        }
        for (let i = 0; i < cands.length; i++) {
            if (secSvg[cands[i]]) return secSvg[cands[i]];
        }

        const raw = String(iconName || "").trim();
        if (raw.indexOf("file://") === 0 || raw.indexOf("image://") === 0) return raw;
        if (raw.length > 0 && raw[0] === "/") return "file://" + raw;

        if (raw) {
            const svcResolved = root._ensureUrlScheme(Services.resolveAppIcon(raw));
            if (svcResolved) return svcResolved;
        }

        for (let i = 0; i < cands.length; i++) {
            const qp = Quickshell.iconPath(cands[i], true);
            if (qp) return root._ensureUrlScheme(qp);
        }
        return "";
    }

    // Secondary fallback URL in case primary format fails to decode in Qt6 Image
    function resolveFallbackIconSource(iconName, appId, primaryUrl) {
        void root._iconIndexRev;
        const themeName = root.activeIconTheme;
        const priSvg = themeName === "Maxy-Mono-Dark" ? root._darkSvgMap : root._blueSvgMap;
        const secSvg = themeName === "Maxy-Mono-Dark" ? root._blueSvgMap : root._darkSvgMap;
        const cands = root._iconCandidates(iconName, appId);

        for (let i = 0; i < cands.length; i++) {
            if (priSvg[cands[i]] && priSvg[cands[i]] !== primaryUrl) return priSvg[cands[i]];
        }
        for (let i = 0; i < cands.length; i++) {
            if (secSvg[cands[i]] && secSvg[cands[i]] !== primaryUrl) return secSvg[cands[i]];
        }
        for (let i = 0; i < cands.length; i++) {
            const qp = root._ensureUrlScheme(Quickshell.iconPath(cands[i], true));
            if (qp && qp !== primaryUrl) return qp;
        }
        return "";
    }

    function _firstGlyphLetter(nameStr) {
        const s = String(nameStr || "").trim();
        if (!s) return "A";
        const m = s.match(/[A-Za-z0-9]/);
        return m ? m[0].toUpperCase() : s[0].toUpperCase();
    }

    readonly property var _featuredApps: ({
        "kitty": 60,
        "helium": 56,
        "librewolf": 54,
        "firefox": 52,
        "spotify": 50,
        "spotify-client": 50,
        "yazi": 48,
        "pcmanfm-qt": 46,
        "nvim": 44,
        "mpv": 42,
        "btop": 40,
        "signal-desktop": 38,
        "org.jellyfin.jellyfindesktop": 36,
        "org.pulseaudio.pavucontrol": 34,
        "ghidra": 32,
        "android-studio": 30,
        "qimgv": 28,
        "ark": 26
    })

    readonly property var quickCommands: [
        {
            isCommand: true,
            id: "cmd-island-sound",
            name: "Island: Sound",
            subtitle: "Open compact #000000 Sound, Media & Mini-Cava popup",
            glyph: "󰎈",
            keywords: "island sound audio volume media music cava compact",
            action: "island-sound"
        },
        {
            isCommand: true,
            id: "cmd-island-walls",
            name: "Island: Wallpapers",
            subtitle: "Browse & apply wallpapers in the Dynamic Island filmstrip",
            glyph: "󰸉",
            keywords: "island wallpapers background filmstrip awww swww",
            action: "island-walls"
        },
        {
            isCommand: true,
            id: "cmd-island-themes",
            name: "Island: Themes",
            subtitle: "Switch color palettes & frosted glass icon themes",
            glyph: "󰔎",
            keywords: "island themes palette colors matugen style",
            action: "island-theme"
        },
        {
            isCommand: true,
            id: "cmd-island-network",
            name: "Island: Wi-Fi & Bluetooth",
            subtitle: "Manage wireless networks & Bluetooth audio devices",
            glyph: "󰤨",
            keywords: "island wifi bluetooth network wireless bt connect",
            action: "island-network"
        },
        {
            isCommand: true,
            id: "cmd-island-hub",
            name: "Island: Control Hub",
            subtitle: "Expand the full #000000 Dynamic Island Control Hub",
            glyph: "󰀻",
            keywords: "island dynamic hub control center expand",
            action: "island-hub"
        },
        {
            isCommand: true,
            id: "cmd-icons-blue",
            name: "Glass Icons: Blue",
            subtitle: "Apply Light-Blue Unicolor Frosted Glass icons (Maxy-Mono-Blue)",
            glyph: "󰔎",
            keywords: "glass icons blue frosted unicolor maxy-mono-blue",
            action: "icons-blue"
        },
        {
            isCommand: true,
            id: "cmd-icons-dark",
            name: "Glass Icons: Dark",
            subtitle: "Apply Dark & Grey Monochrome Frosted Glass icons (Maxy-Mono-Dark)",
            glyph: "󰔎",
            keywords: "glass icons dark grey monochrome frosted maxy-mono-dark",
            action: "icons-dark"
        },
        {
            isCommand: true,
            id: "cmd-random-wall",
            name: "Random Wallpaper",
            subtitle: "Switch to a random wallpaper from ~/Pictures/wallpaper",
            glyph: "󰸉",
            keywords: "random wallpaper cycle background",
            action: "random-wall"
        },
        {
            isCommand: true,
            id: "cmd-lock-screen",
            name: "Lock Screen",
            subtitle: "Lock session with @saneAspect frosted hyprlock screen",
            glyph: "󰌾",
            keywords: "lock screen session hyprlock security",
            action: "lock-screen"
        }
    ]

    function _fuzzyScore(query, target) {
        if (!target) return -1;
        const t = String(target).toLowerCase();
        if (t === query) return 1200;
        if (t.indexOf(query) === 0) return 1000 - Math.min(80, t.length);
        const wordIdx = t.indexOf(" " + query);
        if (wordIdx !== -1) return 860 - Math.min(60, wordIdx);
        const subIdx = t.indexOf(query);
        if (subIdx !== -1) return 720 - Math.min(80, subIdx);
        let qi = 0, firstMatch = -1, lastMatch = -1;
        for (let ti = 0; ti < t.length && qi < query.length; ti++) {
            if (t[ti] === query[qi]) {
                if (firstMatch === -1) firstMatch = ti;
                lastMatch = ti;
                qi++;
            }
        }
        if (qi === query.length) {
            const span = lastMatch - firstMatch + 1;
            return Math.max(120, 420 - (span - query.length) * 12 - firstMatch * 4);
        }
        return -1;
    }

    readonly property var filteredResults: {
        const q = root.queryText.trim().toLowerCase();
        const appsRaw = DesktopEntries.applications.values ? DesktopEntries.applications.values : [];
        const scored = [];
        const seenApps = {};

        // 1. Score DesktopEntries.applications (shown first on instant open so frosted glass app icons are immediately visible!)
        for (let i = 0; i < appsRaw.length; i++) {
            const entry = appsRaw[i];
            if (!entry || entry.noDisplay || !entry.name) continue;
            const appName = String(entry.name);
            const appId = String(entry.id || "");
            const iconKey = String(entry.icon || "");
            const dedupKey = appName.toLowerCase() + "::" + (iconKey || appId).toLowerCase();
            if (seenApps[dedupKey]) continue;
            seenApps[dedupKey] = true;

            if (q === "") {
                const boostKey = (iconKey || appId.replace(/\.desktop$/i, "")).toLowerCase();
                const boost = root._featuredApps[boostKey] || 0;
                scored.push({
                    score: 700 + boost,
                    item: {
                        isCommand: false,
                        entry: entry,
                        id: appId,
                        name: appName,
                        subtitle: String(entry.genericName || entry.comment || appId || "Application"),
                        iconName: iconKey,
                        glyph: ""
                    }
                });
            } else {
                const s1 = root._fuzzyScore(q, appName);
                const s2 = root._fuzzyScore(q, entry.genericName || "");
                const s3 = root._fuzzyScore(q, appId);
                const kw = entry.keywords ? entry.keywords.join(" ") : "";
                const s4 = kw ? root._fuzzyScore(q, kw) : -1;
                const s5 = entry.comment ? (String(entry.comment).toLowerCase().indexOf(q) !== -1 ? 360 : -1) : -1;
                const best = Math.max(s1, s2 > 0 ? s2 - 90 : -1, s3 > 0 ? s3 - 110 : -1, s4 > 0 ? s4 - 100 : -1, s5);
                if (best > 0) {
                    scored.push({
                        score: best,
                        item: {
                            isCommand: false,
                            entry: entry,
                            id: appId,
                            name: appName,
                            subtitle: String(entry.genericName || entry.comment || appId || "Application"),
                            iconName: iconKey,
                            glyph: ""
                        }
                    });
                }
            }
        }

        // 2. Score built-in Spotlight quick commands (Island modes, Glass Icons, Wallpaper, Lock Screen)
        for (let c = 0; c < root.quickCommands.length; c++) {
            const cmd = root.quickCommands[c];
            if (q === "") {
                scored.push({ score: 520 - c, item: cmd });
            } else {
                const sName = root._fuzzyScore(q, cmd.name);
                const sKey = root._fuzzyScore(q, cmd.keywords);
                const best = Math.max(sName, sKey > 0 ? sKey - 70 : -1);
                if (best > 0) scored.push({ score: best + 35, item: cmd });
            }
        }

        scored.sort(function(a, b) {
            if (b.score !== a.score) return b.score - a.score;
            return a.item.name.localeCompare(b.item.name);
        });

        return scored.slice(0, 56).map(function(x) { return x.item; });
    }

    readonly property int maxVisibleRows: root.queryText.trim() === "" ? 6 : 7

    onFilteredResultsChanged: {
        if (root.selectedIndex >= root.filteredResults.length) {
            root.selectedIndex = Math.max(0, root.filteredResults.length - 1);
        }
    }

    onOpenChanged: {
        if (root.open) {
            root.queryText = "";
            root.selectedIndex = 0;
            searchInput.text = "";
            iconThemeFile.reload();
            if (root._iconIndexRev === 0) root.rebuildLocalIconIndex();
            searchInput.forceActiveFocus();
            inputFocusTimer.restart();
        }
    }
    Timer {
        id: inputFocusTimer
        interval: 18
        repeat: false
        onTriggered: if (root.open) searchInput.forceActiveFocus()
    }

    Component.onCompleted: {
        iconThemeFile.reload();
        root.rebuildLocalIconIndex();
    }

    function executeSelected(idx) {
        const list = root.filteredResults;
        if (idx < 0 || idx >= list.length) return;
        const chosen = list[idx];
        Services.closeSpotlight();
        if (chosen.isCommand) {
            if (chosen.action === "island-sound") Services.openIsland("sound");
            else if (chosen.action === "island-walls") Services.openIsland("walls");
            else if (chosen.action === "island-theme") Services.openIsland("theme");
            else if (chosen.action === "island-network") Services.openIsland("network");
            else if (chosen.action === "island-hub") Services.openIsland("hub");
            else if (chosen.action === "random-wall") Services.randomWallpaper();
            else if (chosen.action === "icons-blue") Services.setIconVariant("blue");
            else if (chosen.action === "icons-dark") Services.setIconVariant("dark");
            else if (chosen.action === "lock-screen") Services.lockScreen();
            return;
        }
        const entry = chosen.entry;
        if (!entry) return;
        if (entry.runInTerminal && entry.command && entry.command.length > 0) {
            Quickshell.execDetached(["kitty", "-e"].concat(entry.command));
        } else {
            entry.execute();
        }
    }

    function moveSelection(delta) {
        const count = root.filteredResults.length;
        if (count === 0) return;
        root.selectedIndex = (root.selectedIndex + delta + count) % count;
        resultsList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
    }

    FocusScope {
        anchors.fill: parent
        focus: true

        // Transparent click-outside backdrop (alpha = 0 so compositor 3-pass blur ONLY blurs spotlightCard)
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: function(m) {
                m.accepted = true;
                Services.closeSpotlight();
            }
        }

        // @saneAspect Centered Upper-Third Dark Frosted Glass Card (width: 580, radius: 18, #1A1D24BF, 1px #FFFFFF2E)
        Rectangle {
            id: spotlightCard
            width: 580
            height: cardCol.implicitHeight
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.max(84, Math.round(parent.height * 0.20))
            radius: 18
            color: Qt.rgba(26 / 255, 29 / 255, 36 / 255, 191 / 255)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 46 / 255)
            clip: true

            Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                hoverEnabled: true
                onPressed: function(m) { m.accepted = true; }
            }

            // Subtle inner top specular glass highlight
            Rectangle {
                anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 18; rightMargin: 18; topMargin: 1 }
                height: 1
                color: Qt.rgba(1, 1, 1, 0.11)
            }

            Column {
                id: cardCol
                width: parent.width
                spacing: 0

                // Search Input Header (height: 56px)
                Item {
                    width: parent.width
                    height: 56

                    Row {
                        id: searchRow
                        anchors { fill: parent; leftMargin: 18; rightMargin: 16 }
                        spacing: 12

                        Item {
                            width: 20
                            height: searchRow.height

                            OpticalGlyph {
                                width: 20
                                height: 20
                                anchors.centerIn: parent
                                text: "󰍉"
                                paintedSize: 17
                                color: Theme.frostBlue
                            }
                        }

                        Item {
                            width: searchRow.width - 20 - 94 - 24
                            height: searchRow.height

                            Text {
                                visible: searchInput.text === ""
                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                textFormat: Text.PlainText
                                text: "Search applications & Island actions…"
                                color: Qt.rgba(1, 1, 1, 0.42)
                                font { family: Theme.fontFamily; pixelSize: 14; weight: Font.Normal }
                            }

                            TextInput {
                                id: searchInput
                                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                                color: Theme.frostFg
                                selectionColor: Theme.alpha(Theme.frostBlue, 0.35)
                                selectedTextColor: "#FFFFFF"
                                clip: true
                                focus: true
                                font { family: Theme.fontFamily; pixelSize: 15; weight: Font.Medium }
                                onTextChanged: {
                                    root.queryText = text;
                                    root.selectedIndex = 0;
                                    resultsList.contentY = 0;
                                }
                                Keys.onPressed: function(e) {
                                    if (e.key === Qt.Key_Escape) {
                                        e.accepted = true;
                                        Services.closeSpotlight();
                                    } else if (e.key === Qt.Key_Down || (e.key === Qt.Key_N && (e.modifiers & Qt.ControlModifier))) {
                                        e.accepted = true;
                                        root.moveSelection(1);
                                    } else if (e.key === Qt.Key_Up || (e.key === Qt.Key_P && (e.modifiers & Qt.ControlModifier))) {
                                        e.accepted = true;
                                        root.moveSelection(-1);
                                    } else if (e.key === Qt.Key_PageDown) {
                                        e.accepted = true;
                                        root.moveSelection(6);
                                    } else if (e.key === Qt.Key_PageUp) {
                                        e.accepted = true;
                                        root.moveSelection(-6);
                                    } else if (e.key === Qt.Key_Tab) {
                                        e.accepted = true;
                                        root.moveSelection(1);
                                    } else if (e.key === Qt.Key_Backtab) {
                                        e.accepted = true;
                                        root.moveSelection(-1);
                                    } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                                        e.accepted = true;
                                        root.executeSelected(root.selectedIndex);
                                    }
                                }
                            }
                        }

                        // Counter + ESC pill cluster
                        Item {
                            width: 94
                            height: searchRow.height

                            Text {
                                anchors { right: escBadge.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                textFormat: Text.PlainText
                                text: root.filteredResults.length > 0
                                    ? ((root.selectedIndex + 1) + "/" + root.filteredResults.length)
                                    : "0/0"
                                color: Qt.rgba(166 / 255, 174 / 255, 188 / 255, 0.72)
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: 10
                                    weight: Font.Medium
                                    features: ({ "tnum": 1 })
                                }
                            }

                            Rectangle {
                                id: escBadge
                                width: 40
                                height: 22
                                radius: 6
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                color: escMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.15)
                                Text {
                                    anchors.centerIn: parent
                                    textFormat: Text.PlainText
                                    text: "ESC"
                                    color: Theme.frostFgDim
                                    font { family: Theme.fontFamily; pixelSize: 9; weight: Font.DemiBold }
                                }
                                MouseArea {
                                    id: escMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.closeSpotlight()
                                }
                            }
                        }
                    }
                }

                // Hairline divider
                Rectangle {
                    visible: root.filteredResults.length > 0 || root.queryText.trim() !== ""
                    width: parent.width
                    height: 1
                    color: Qt.rgba(1, 1, 1, 0.10)
                }

                // Results List (6 sleek rows immediately on open, expanding smoothly up to 7 when typing)
                Item {
                    width: parent.width
                    height: root.filteredResults.length > 0
                        ? (Math.min(root.filteredResults.length, root.maxVisibleRows) * 48 + 14)
                        : (root.queryText.trim() !== "" ? 56 : 0)

                    Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                    ListView {
                        id: resultsList
                        visible: root.filteredResults.length > 0
                        anchors { fill: parent; topMargin: 7; bottomMargin: 7; leftMargin: 8; rightMargin: 8 }
                        clip: true
                        spacing: 2
                        cacheBuffer: 384
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.filteredResults

                        delegate: Rectangle {
                            id: resultRow
                            required property var modelData
                            required property int index
                            readonly property bool isSelected: index === root.selectedIndex
                            readonly property string primaryIconUrl: modelData.isCommand
                                ? ""
                                : root.resolveIconSource(modelData.iconName, modelData.id)
                            readonly property string fallbackIconUrl: modelData.isCommand
                                ? ""
                                : root.resolveFallbackIconSource(modelData.iconName, modelData.id, primaryIconUrl)
                            property bool useFallbackUrl: false
                            readonly property string effectiveIconUrl: useFallbackUrl ? fallbackIconUrl : primaryIconUrl

                            onPrimaryIconUrlChanged: useFallbackUrl = false

                            width: resultsList.width
                            height: 46
                            radius: 11
                            color: isSelected
                                ? Qt.rgba(125 / 255, 196 / 255, 228 / 255, 0.20)
                                : (rowMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                            border.width: isSelected ? 1 : 0
                            border.color: Qt.rgba(125 / 255, 196 / 255, 228 / 255, 0.42)

                            Row {
                                id: rowContent
                                anchors { fill: parent; leftMargin: 10; rightMargin: 12 }
                                spacing: 12

                                // 32px Unicolor Frosted Glass App Icon + Guaranteed Frosted Squircle Fallback
                                Item {
                                    width: 32
                                    height: rowContent.height

                                    Item {
                                        width: 32
                                        height: 32
                                        anchors.centerIn: parent

                                        Image {
                                            id: appIconImg
                                            visible: !resultRow.modelData.isCommand
                                                && resultRow.effectiveIconUrl !== ""
                                                && status === Image.Ready
                                            anchors.fill: parent
                                            source: resultRow.effectiveIconUrl
                                            sourceSize: Qt.size(64, 64)
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            mipmap: true
                                            asynchronous: false
                                            cache: true
                                            onStatusChanged: {
                                                if (status === Image.Error
                                                    && !resultRow.useFallbackUrl
                                                    && resultRow.fallbackIconUrl !== "") {
                                                    resultRow.useFallbackUrl = true;
                                                }
                                            }
                                        }

                                        // Sleek translucent frosted glass squircle fallback (0% chance of blank icon box!)
                                        Rectangle {
                                            visible: resultRow.modelData.isCommand
                                                || resultRow.effectiveIconUrl === ""
                                                || appIconImg.status === Image.Error
                                                || appIconImg.status !== Image.Ready
                                            anchors.fill: parent
                                            radius: 8
                                            gradient: Gradient {
                                                GradientStop {
                                                    position: 0.0
                                                    color: root.isDarkIconTheme
                                                        ? Qt.rgba(226 / 255, 232 / 255, 240 / 255, 0.16)
                                                        : Qt.rgba(125 / 255, 196 / 255, 228 / 255, 0.24)
                                                }
                                                GradientStop {
                                                    position: 1.0
                                                    color: root.isDarkIconTheme
                                                        ? Qt.rgba(100 / 255, 110 / 255, 126 / 255, 0.14)
                                                        : Qt.rgba(44 / 255, 92 / 255, 128 / 255, 0.20)
                                                }
                                            }
                                            border.width: 1
                                            border.color: root.isDarkIconTheme
                                                ? Qt.rgba(1, 1, 1, 0.26)
                                                : Qt.rgba(186 / 255, 230 / 255, 253 / 255, 0.40)

                                            // Top glass squircle specular highlight
                                            Rectangle {
                                                anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 5; rightMargin: 5; topMargin: 1 }
                                                height: 1
                                                color: Qt.rgba(1, 1, 1, 0.18)
                                            }

                                            OpticalGlyph {
                                                visible: resultRow.modelData.isCommand
                                                anchors.centerIn: parent
                                                width: 16
                                                height: 16
                                                text: resultRow.modelData.isCommand ? resultRow.modelData.glyph : ""
                                                paintedSize: 14
                                                color: root.isDarkIconTheme ? "#ECEFF4" : "#BAE6FD"
                                            }

                                            Text {
                                                visible: !resultRow.modelData.isCommand
                                                anchors.centerIn: parent
                                                textFormat: Text.PlainText
                                                text: root._firstGlyphLetter(resultRow.modelData.name)
                                                color: root.isDarkIconTheme ? "#ECEFF4" : "#E0F4FF"
                                                font { family: Theme.fontFamily; pixelSize: 14; weight: Font.Bold }
                                            }
                                        }
                                    }
                                }

                                // App / Command Title & Subtitle
                                Item {
                                    width: rowContent.width - 32 - 58 - 24
                                    height: rowContent.height

                                    Column {
                                        width: parent.width
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 1

                                        Text {
                                            width: parent.width
                                            textFormat: Text.PlainText
                                            text: resultRow.modelData.name
                                            color: "#F5F7FA"
                                            font { family: Theme.fontFamily; pixelSize: 13; weight: Font.DemiBold }
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            width: parent.width
                                            textFormat: Text.PlainText
                                            text: resultRow.modelData.subtitle
                                            color: resultRow.isSelected ? "#CBEBFF" : Theme.frostFgDim
                                            font { family: Theme.fontFamily; pixelSize: 10 }
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                // Right Action Badge
                                Item {
                                    width: 58
                                    height: rowContent.height

                                    Rectangle {
                                        width: 58
                                        height: 20
                                        radius: 6
                                        anchors.centerIn: parent
                                        color: resultRow.isSelected ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(1, 1, 1, 0.05)
                                        border.width: 1
                                        border.color: Qt.rgba(1, 1, 1, resultRow.isSelected ? 0.25 : 0.10)
                                        Text {
                                            anchors.centerIn: parent
                                            textFormat: Text.PlainText
                                            text: resultRow.isSelected
                                                ? (resultRow.modelData.isCommand ? "↵ Run" : "↵ Open")
                                                : (resultRow.modelData.isCommand ? "Action" : "App")
                                            color: resultRow.isSelected ? "#FFFFFF" : Theme.frostFgDim
                                            font { family: Theme.fontFamily; pixelSize: 9; weight: Font.Medium }
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPositionChanged: root.selectedIndex = resultRow.index
                                onClicked: root.executeSelected(resultRow.index)
                            }
                        }
                    }

                    Text {
                        visible: root.filteredResults.length === 0 && root.queryText.trim() !== ""
                        anchors.centerIn: parent
                        textFormat: Text.PlainText
                        text: "No matching applications or quick actions"
                        color: Theme.frostFgDim
                        font { family: Theme.fontFamily; pixelSize: 12 }
                    }
                }
            }
        }
    }
}
// qmllint enable uncreatable-type
