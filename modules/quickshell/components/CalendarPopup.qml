import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// Upstream Omarchy sharp-bordered Calendar & Quick Panel (matching shell/plugins/panels/clock/Panel.qml)
// Full-screen transparent WlrLayer.Overlay when open so clicking ANYWHERE outside the card or pressing Esc closes it immediately.
PanelWindow {
    id: root

    required property var barWindow
    required property Item anchorItem
    property bool open: false
    signal requestClose()

    property int monthOffset: 0

    screen: root.barWindow ? root.barWindow.screen : null
    visible: root.open
    color: "transparent"

    WlrLayershell.namespace: "omarchy-calendar"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    onOpenChanged: {
        if (root.open) {
            root.monthOffset = 0;
            keyScope.forceActiveFocus();
            focusTimer.restart();
        }
    }

    Timer {
        id: focusTimer
        interval: 15
        repeat: false
        onTriggered: {
            if (root.open) keyScope.forceActiveFocus();
        }
    }

    // Keep centered horizontally directly beneath the centered bar clock
    readonly property real targetCenterX: root.width / 2

    readonly property date viewedMonthDate: {
        const now = Services.currentDate;
        return new Date(now.getFullYear(), now.getMonth() + root.monthOffset, 1, 12);
    }

    readonly property string viewedMonthLabel: viewedMonthDate.toLocaleString(Services.enLocale, "MMMM yyyy")

    readonly property var calendarRows: {
        const now = Services.currentDate;
        const year = root.viewedMonthDate.getFullYear();
        const month = root.viewedMonthDate.getMonth();
        const firstDow = (new Date(year, month, 1).getDay() + 6) % 7; // Monday = 0
        const daysInMonth = new Date(year, month + 1, 0).getDate();
        const daysInPrev = new Date(year, month, 0).getDate();

        const cells = [];
        for (let i = firstDow - 1; i >= 0; i--) {
            const d = daysInPrev - i;
            cells.push({ dateObj: new Date(year, month - 1, d, 12), day: d, inMonth: false, isToday: false });
        }
        for (let d = 1; d <= daysInMonth; d++) {
            const isToday = (d === now.getDate() && month === now.getMonth() && year === now.getFullYear());
            cells.push({ dateObj: new Date(year, month, d, 12), day: d, inMonth: true, isToday: isToday });
        }
        while (cells.length % 7 !== 0) {
            const d = cells.length - (firstDow + daysInMonth) + 1;
            cells.push({ dateObj: new Date(year, month + 1, d, 12), day: d, inMonth: false, isToday: false });
        }

        const weeks = [];
        for (let w = 0; w < cells.length; w += 7) {
            const slice = cells.slice(w, w + 7);
            weeks.push({
                weekNum: Services.isoWeekNumber(slice[3].dateObj),
                days: slice
            });
        }
        return weeks;
    }

    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: true

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q) {
                event.accepted = true;
                root.requestClose();
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
                event.accepted = true;
                root.monthOffset -= 1;
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
                event.accepted = true;
                root.monthOffset += 1;
            } else if (event.key === Qt.Key_0 || event.key === Qt.Key_Home || event.key === Qt.Key_T) {
                event.accepted = true;
                root.monthOffset = 0;
            }
        }

        // Full-screen click-outside catcher (closes on any click anywhere outside mainCard)
        MouseArea {
            id: backdropMouse
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: function(mouse) {
                mouse.accepted = true;
                root.requestClose();
            }
        }

        Rectangle {
            id: mainCard
            width: 316
            height: contentCol.implicitHeight + 28
            anchors.horizontalCenter: parent.horizontalCenter
            y: Theme.barHeight + 6
            radius: Theme.cornerRadius
            color: Theme.bg
            border.width: 1
            border.color: Theme.alpha(Theme.fg, 0.4)

            // Absorb clicks inside the card so they don't fall through to backdropMouse
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                hoverEnabled: true
                onPressed: function(mouse) {
                    mouse.accepted = true;
                }
            }

            WheelHandler {
                onWheel: function(event) {
                    if (event.angleDelta.y !== 0) {
                        root.monthOffset += (event.angleDelta.y > 0 ? -1 : 1);
                    }
                }
            }

        Column {
            id: contentCol
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 14
            spacing: 12

            // Header: Month Year + Chevrons
            Item {
                width: contentCol.width
                height: 24

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: root.viewedMonthLabel.toUpperCase()
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    font.weight: Font.Bold
                    font.letterSpacing: 0.8
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Repeater {
                        model: [
                            { label: "‹", step: -1 },
                            { label: "•", step: 0 },
                            { label: "›", step: 1 }
                        ]

                        delegate: Rectangle {
                            width: 22
                            height: 22
                            radius: Theme.cornerRadius
                            color: navMouse.containsMouse ? Theme.alpha(Theme.fg, 0.08) : Theme.alpha(Theme.fg, 0.04)
                            border.width: 1
                            border.color: Theme.alpha(Theme.fg, navMouse.containsMouse ? 0.35 : 0.18)

                            Text {
                                anchors.centerIn: parent
                                textFormat: Text.PlainText
                                text: modelData.label
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                            }

                            MouseArea {
                                id: navMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (modelData.step === 0) root.monthOffset = 0;
                                    else root.monthOffset += modelData.step;
                                }
                            }
                        }
                    }
                }
            }

            // Calendar Grid with ISO Week Column ("W")
            Column {
                width: contentCol.width
                spacing: 4

                readonly property real wkColW: 28
                readonly property real dayColW: (contentCol.width - wkColW) / 7

                Row {
                    width: contentCol.width

                    Item {
                        width: 28
                        height: 20
                        Text {
                            anchors.centerIn: parent
                            textFormat: Text.PlainText
                            text: "W"
                            color: Theme.muted
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }
                    }

                    Repeater {
                        model: ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]
                        delegate: Item {
                            width: (contentCol.width - 28) / 7
                            height: 20
                            Text {
                                anchors.centerIn: parent
                                textFormat: Text.PlainText
                                text: modelData
                                color: Theme.muted
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.Bold
                            }
                        }
                    }
                }

                Repeater {
                    model: root.calendarRows
                    delegate: Row {
                        required property var modelData
                        width: contentCol.width
                        height: 26

                        Item {
                            width: 28
                            height: 26
                            Text {
                                anchors.centerIn: parent
                                textFormat: Text.PlainText
                                text: modelData.weekNum
                                color: Theme.alpha(Theme.muted, 0.8)
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }
                        }

                        Repeater {
                            model: modelData.days
                            delegate: Item {
                                required property var modelData
                                width: (contentCol.width - 28) / 7
                                height: 26

                                Rectangle {
                                    width: 28
                                    height: 22
                                    radius: Theme.cornerRadius
                                    anchors.centerIn: parent
                                    color: modelData.isToday ? Theme.alpha(Theme.fg, 0.18) : "transparent"
                                    border.width: modelData.isToday ? 1 : 0
                                    border.color: Theme.fg

                                    Text {
                                        anchors.centerIn: parent
                                        textFormat: Text.PlainText
                                        text: String(modelData.day)
                                        color: modelData.inMonth ? Theme.fg : Theme.alpha(Theme.muted, 0.45)
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        font.weight: modelData.isToday ? Font.Bold : Font.Normal
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // MPRIS transport row when media player is active/available
            Rectangle {
                visible: Services.mediaAvailable
                width: contentCol.width
                height: 44
                radius: Theme.cornerRadius
                color: Theme.alpha(Theme.fg, 0.04)
                border.width: 1
                border.color: Theme.alpha(Theme.fg, 0.2)

                Row {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 8

                    Column {
                        width: parent.width - transportRow.width - 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width
                            textFormat: Text.PlainText
                            text: Services.mediaTitle
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            textFormat: Text.PlainText
                            text: Services.mediaArtist !== "" ? Services.mediaArtist : Services.mediaIdentity
                            color: Theme.muted
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }

                    Row {
                        id: transportRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Repeater {
                            model: [
                                { icon: "󰒮", act: "prev" },
                                { icon: Services.mediaPlaying ? "󰏤" : "󰐊", act: "toggle" },
                                { icon: "󰒭", act: "next" }
                            ]

                            delegate: Rectangle {
                                width: 24
                                height: 24
                                radius: Theme.cornerRadius
                                color: tMouse.containsMouse ? Theme.alpha(Theme.fg, 0.12) : "transparent"
                                border.width: 1
                                border.color: Theme.alpha(Theme.fg, 0.25)

                                OpticalGlyph {
                                    width: 14
                                    height: 14
                                    anchors.centerIn: parent
                                    text: modelData.icon
                                    paintedSize: 11
                                    color: Theme.fg
                                }

                                MouseArea {
                                    id: tMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.act === "prev") Services.mediaPrev();
                                        else if (modelData.act === "toggle") Services.mediaToggle();
                                        else if (modelData.act === "next") Services.mediaNext();
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Quick NixOS Theme & Wallpaper Actions Footer
            Row {
                width: contentCol.width
                spacing: 8

                Repeater {
                    model: [
                        { label: " Theme: " + Theme.displayName, act: "theme" },
                        { label: "Wallpaper", act: "wall" }
                    ]

                    delegate: Rectangle {
                        width: index === 0 ? (contentCol.width * 0.62 - 4) : (contentCol.width * 0.38 - 4)
                        height: 26
                        radius: Theme.cornerRadius
                        color: actMouse.containsMouse ? Theme.alpha(Theme.fg, 0.08) : Theme.alpha(Theme.fg, 0.04)
                        border.width: 1
                        border.color: Theme.alpha(Theme.fg, actMouse.containsMouse ? 0.4 : 0.2)

                        Text {
                            anchors.centerIn: parent
                            width: parent.width - 12
                            horizontalAlignment: Text.AlignHCenter
                            textFormat: Text.PlainText
                            text: modelData.label
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            id: actMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.requestClose();
                                if (modelData.act === "theme") Services.openThemeMenu();
                                else Services.openWallpaperMenu();
                            }
                        }
                    }
                }
            }
        }
        }
    }
}
