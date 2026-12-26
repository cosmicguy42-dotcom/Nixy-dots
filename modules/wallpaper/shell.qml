import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// =============================================================================
// Image-Only Horizontal Filmstrip Wallpaper Changer
// Zero text labels, zero filenames, zero paths, zero icons, zero header/footer.
// Sharp 0px corners, single centered horizontal row, 3px accent highlight.
// =============================================================================
PanelWindow {
    id: root

    WlrLayershell.namespace: "omarchy-wallpaper-picker"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    readonly property string homeDir: Quickshell.env("HOME")
    readonly property int cardWidth: 352
    readonly property int cardHeight: 198
    readonly property int cardSpacing: 12

    property color cAccent: "#7aa2f7"
    property color cBorder: "#3b4261"
    property var items: []
    property string currentWallpaper: ""
    property bool _initialized: false
    property bool _positioned: false

    function validHex(val, fb) {
        if (typeof val === "string" && /^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8}|[0-9a-fA-F]{3})$/.test(val.trim())) {
            return val.trim();
        }
        return fb;
    }

    function parseColors(raw) {
        if (!raw) return;
        let obj = null;
        try {
            obj = JSON.parse(raw);
        } catch (e) {
            return;
        }
        if (!obj || typeof obj !== "object") return;
        root.cAccent = validHex(obj.accent, "#7aa2f7");
        root.cBorder = validHex(obj.border || obj.muted, "#3b4261");
    }

    function ensureCentered() {
        if (root._initialized && !root._positioned && strip.width > 0 && strip.count > 0) {
            root._positioned = true;
            strip.positionViewAtIndex(strip.currentIndex, ListView.Center);
        }
    }

    function parseIndex(raw) {
        if (!raw) return;
        let obj = null;
        try {
            obj = JSON.parse(raw);
        } catch (e) {
            return;
        }
        if (!obj || typeof obj !== "object") return;
        if (typeof obj.current_wallpaper === "string") {
            root.currentWallpaper = obj.current_wallpaper;
        }
        if (Array.isArray(obj.items)) {
            root.items = obj.items;
        }
        if (!root._initialized && root.items.length > 0) {
            root._initialized = true;
            let idx = 0;
            for (let i = 0; i < root.items.length; i++) {
                if (root.items[i].path === root.currentWallpaper) {
                    idx = i;
                    break;
                }
            }
            strip.currentIndex = idx;
            Qt.callLater(root.ensureCentered);
        }
    }

    function applyCurrent() {
        if (strip.currentIndex < 0 || strip.currentIndex >= root.items.length) return;
        const item = root.items[strip.currentIndex];
        if (!item || !item.path) return;
        Quickshell.execDetached(["sh", "-c", "export PATH=\"$HOME/.local/bin:$PATH\"; exec omarchy-wallpaper apply-selected \"$1\"", "--", item.path]);
        quitTimer.restart();
    }

    Timer {
        id: quitTimer
        interval: 40
        repeat: false
        onTriggered: Qt.quit()
    }

    FileView {
        id: colorsFile
        path: root.homeDir + "/.config/quickshell/colors.json"
        watchChanges: true
        preload: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.parseColors(colorsFile.text())
    }

    FileView {
        id: indexFile
        path: root.homeDir + "/.cache/wallpaper-thumbs/index.json"
        watchChanges: false
        preload: true
        printErrors: false
        onLoaded: root.parseIndex(indexFile.text())
    }

    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: true

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q) {
                event.accepted = true;
                Qt.quit();
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
                event.accepted = true;
                strip.decrementCurrentIndex();
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
                event.accepted = true;
                strip.incrementCurrentIndex();
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                event.accepted = true;
                root.applyCurrent();
            }
        }

        // Fullscreen dim semi-transparent backdrop (0px sharp geometry)
        Rectangle {
            anchors.fill: parent
            radius: 0
            color: Qt.rgba(0, 0, 0, 0.65)

            MouseArea {
                anchors.fill: parent
                onClicked: Qt.quit()
                onWheel: function(wheel) {
                    if (wheel.angleDelta.y < 0 || wheel.angleDelta.x < 0) {
                        strip.incrementCurrentIndex();
                    } else if (wheel.angleDelta.y > 0 || wheel.angleDelta.x > 0) {
                        strip.decrementCurrentIndex();
                    }
                }
            }
        }

        // Single Horizontal Filmstrip Row Across Vertical Center
        ListView {
            id: strip
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: root.cardHeight
            orientation: ListView.Horizontal
            spacing: root.cardSpacing
            model: root.items
            clip: false
            keyNavigationWraps: true
            boundsBehavior: Flickable.StopAtBounds
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: Math.round((width - root.cardWidth) / 2)
            preferredHighlightEnd: Math.round((width + root.cardWidth) / 2)
            highlightMoveDuration: 150

            onWidthChanged: root.ensureCentered()
            onCountChanged: root.ensureCentered()

            delegate: Rectangle {
                id: frame
                required property var modelData
                required property int index

                readonly property bool selected: ListView.isCurrentItem

                width: root.cardWidth
                height: root.cardHeight
                radius: 0
                color: "#000000"
                border.width: selected ? 3 : 1
                border.color: selected ? root.cAccent : root.cBorder
                opacity: selected ? 1.0 : 0.78

                Behavior on opacity {
                    NumberAnimation { duration: 110 }
                }

                Item {
                    anchors.fill: parent
                    anchors.margins: frame.border.width
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: "file://" + (frame.modelData.thumb || frame.modelData.path)
                        sourceSize: Qt.size(480, 270)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        smooth: true
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        strip.currentIndex = frame.index;
                        root.applyCurrent();
                    }
                    onWheel: function(wheel) {
                        if (wheel.angleDelta.y < 0 || wheel.angleDelta.x < 0) {
                            strip.incrementCurrentIndex();
                        } else if (wheel.angleDelta.y > 0 || wheel.angleDelta.x > 0) {
                            strip.decrementCurrentIndex();
                        }
                    }
                }
            }
        }
    }
}
