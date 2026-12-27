import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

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

    function validHex(v, fb) {
        return (typeof v === "string" && /^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8}|[0-9a-fA-F]{3})$/.test(v.trim()))
            ? v.trim()
            : fb;
    }

    function parseColors(raw) {
        if (!raw) return;
        try {
            const o = JSON.parse(raw);
            if (o && typeof o === "object") {
                root.cAccent = validHex(o.accent, "#7aa2f7");
                root.cBorder = validHex(o.border || o.muted, "#3b4261");
            }
        } catch (e) {}
    }

    function ensureCentered() {
        if (root._initialized && !root._positioned && strip.width > 0 && strip.count > 0) {
            root._positioned = true;
            strip.positionViewAtIndex(strip.currentIndex, ListView.Center);
        }
    }

    function parseIndex(raw) {
        if (!raw) return;
        try {
            const o = JSON.parse(raw);
            if (!o || typeof o !== "object") return;
            if (typeof o.current_wallpaper === "string") {
                root.currentWallpaper = o.current_wallpaper;
            }
            if (Array.isArray(o.items)) {
                root.items = o.items;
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
        } catch (e) {}
    }

    function applyCurrent() {
        const item = (strip.currentIndex >= 0 && strip.currentIndex < root.items.length)
            ? root.items[strip.currentIndex]
            : null;
        if (!item || !item.path) return;
        Quickshell.execDetached([
            "sh",
            "-c",
            "export PATH=\"$HOME/.local/bin:$PATH\"; exec omarchy-wallpaper apply-selected \"$1\"",
            "--",
            item.path
        ]);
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
        anchors.fill: parent
        focus: true

        Keys.onPressed: function(e) {
            if (e.key === Qt.Key_Escape || e.key === Qt.Key_Q) {
                e.accepted = true;
                Qt.quit();
            } else if (e.key === Qt.Key_Left || e.key === Qt.Key_H) {
                e.accepted = true;
                strip.decrementCurrentIndex();
            } else if (e.key === Qt.Key_Right || e.key === Qt.Key_L) {
                e.accepted = true;
                strip.incrementCurrentIndex();
            } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                e.accepted = true;
                root.applyCurrent();
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: 0
            color: Qt.rgba(0, 0, 0, 0.65)

            MouseArea {
                anchors.fill: parent
                onClicked: Qt.quit()
                onWheel: function(w) {
                    if (w.angleDelta.y < 0 || w.angleDelta.x < 0) {
                        strip.incrementCurrentIndex();
                    } else if (w.angleDelta.y > 0 || w.angleDelta.x > 0) {
                        strip.decrementCurrentIndex();
                    }
                }
            }
        }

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
                    onWheel: function(w) {
                        if (w.angleDelta.y < 0 || w.angleDelta.x < 0) {
                            strip.incrementCurrentIndex();
                        } else if (w.angleDelta.y > 0 || w.angleDelta.x > 0) {
                            strip.decrementCurrentIndex();
                        }
                    }
                }
            }
        }
    }
}
