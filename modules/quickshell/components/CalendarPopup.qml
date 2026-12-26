import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: root
    required property var barWindow; required property Item anchorItem
    property bool open: false; property int monthOffset: 0
    signal requestClose()

    screen: root.barWindow ? root.barWindow.screen : null; visible: root.open; color: "transparent"
    WlrLayershell.namespace: "omarchy-calendar"; WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore; anchors { top: true; bottom: true; left: true; right: true }

    onOpenChanged: if (root.open) { root.monthOffset = 0; keyScope.forceActiveFocus(); focusTimer.restart(); }
    Timer { id: focusTimer; interval: 15; repeat: false; onTriggered: if (root.open) keyScope.forceActiveFocus() }

    readonly property date viewedMonthDate: new Date(Services.currentDate.getFullYear(), Services.currentDate.getMonth() + root.monthOffset, 1, 12)
    readonly property string viewedMonthLabel: viewedMonthDate.toLocaleString(Services.enLocale, "MMMM yyyy")
    readonly property var calendarRows: {
        const now = Services.currentDate, yr = root.viewedMonthDate.getFullYear(), mo = root.viewedMonthDate.getMonth();
        const firstDow = (new Date(yr, mo, 1).getDay() + 6) % 7, daysIn = new Date(yr, mo + 1, 0).getDate(), daysPrev = new Date(yr, mo, 0).getDate(), cells = [], weeks = [];
        for (let i = firstDow - 1; i >= 0; i--) cells.push({ dateObj: new Date(yr, mo - 1, daysPrev - i, 12), day: daysPrev - i, inMonth: false, isToday: false });
        for (let d = 1; d <= daysIn; d++) cells.push({ dateObj: new Date(yr, mo, d, 12), day: d, inMonth: true, isToday: d === now.getDate() && mo === now.getMonth() && yr === now.getFullYear() });
        while (cells.length % 7 !== 0) { const d = cells.length - (firstDow + daysIn) + 1; cells.push({ dateObj: new Date(yr, mo + 1, d, 12), day: d, inMonth: false, isToday: false }); }
        for (let w = 0; w < cells.length; w += 7) weeks.push({ weekNum: Services.isoWeekNumber(cells[w + 3].dateObj), days: cells.slice(w, w + 7) });
        return weeks;
    }

    FocusScope {
        id: keyScope; anchors.fill: parent; focus: true
        Keys.onPressed: function(e) {
            if (e.key === Qt.Key_Escape || e.key === Qt.Key_Q) { e.accepted = true; root.requestClose(); }
            else if (e.key === Qt.Key_Left || e.key === Qt.Key_H) { e.accepted = true; root.monthOffset -= 1; }
            else if (e.key === Qt.Key_Right || e.key === Qt.Key_L) { e.accepted = true; root.monthOffset += 1; }
            else if (e.key === Qt.Key_0 || e.key === Qt.Key_Home || e.key === Qt.Key_T) { e.accepted = true; root.monthOffset = 0; }
        }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: function(m) { m.accepted = true; root.requestClose(); } }

        Rectangle {
            width: 316; height: contentCol.implicitHeight + 28; anchors.horizontalCenter: parent.horizontalCenter; y: Theme.barHeight + 6
            radius: Theme.cornerRadius; color: Theme.bg; border { width: 1; color: Theme.alpha(Theme.fg, 0.4) }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onPressed: function(m) { m.accepted = true; } }
            WheelHandler { onWheel: function(e) { if (e.angleDelta.y !== 0) root.monthOffset += (e.angleDelta.y > 0 ? -1 : 1); } }

            Column {
                id: contentCol; anchors { top: parent.top; left: parent.left; right: parent.right; margins: 14 } spacing: 12
                Item {
                    width: contentCol.width; height: 24
                    Text { anchors { left: parent.left; verticalCenter: parent.verticalCenter } textFormat: Text.PlainText; text: root.viewedMonthLabel.toUpperCase(); color: Theme.fg; font { family: Theme.fontFamily; pixelSize: Theme.fontSize; weight: Font.Bold; letterSpacing: 0.8 } }
                    Row {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 4
                        Repeater {
                            model: [{ label: "‹", step: -1 }, { label: "•", step: 0 }, { label: "›", step: 1 }]
                            delegate: Rectangle {
                                width: 22; height: 22; radius: Theme.cornerRadius; color: Theme.alpha(Theme.fg, navMouse.containsMouse ? 0.08 : 0.04); border { width: 1; color: Theme.alpha(Theme.fg, navMouse.containsMouse ? 0.35 : 0.18) }
                                Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: modelData.label; color: Theme.fg; font { family: Theme.fontFamily; pixelSize: Theme.fontSize } }
                                MouseArea { id: navMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.monthOffset = modelData.step === 0 ? 0 : root.monthOffset + modelData.step }
                            }
                        }
                    }
                }
                Column {
                    width: contentCol.width; spacing: 4
                    Row {
                        width: contentCol.width
                        Repeater { model: ["W", "MO", "TU", "WE", "TH", "FR", "SA", "SU"]; delegate: Item { width: index === 0 ? 28 : (contentCol.width - 28) / 7; height: 20; Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: modelData; color: Theme.muted; font { family: Theme.fontFamily; pixelSize: 10; weight: Font.Bold } } } }
                    }
                    Repeater {
                        model: root.calendarRows
                        delegate: Row {
                            required property var modelData; width: contentCol.width; height: 26
                            Item { width: 28; height: 26; Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: modelData.weekNum; color: Theme.alpha(Theme.muted, 0.8); font { family: Theme.fontFamily; pixelSize: 10 } } }
                            Repeater {
                                model: modelData.days
                                delegate: Item {
                                    required property var modelData; width: (contentCol.width - 28) / 7; height: 26
                                    Rectangle { width: 28; height: 22; radius: Theme.cornerRadius; anchors.centerIn: parent; color: modelData.isToday ? Theme.alpha(Theme.fg, 0.18) : "transparent"; border { width: modelData.isToday ? 1 : 0; color: Theme.fg } Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: String(modelData.day); color: modelData.inMonth ? Theme.fg : Theme.alpha(Theme.muted, 0.45); font { family: Theme.fontFamily; pixelSize: 11; weight: modelData.isToday ? Font.Bold : Font.Normal } } }
                                }
                            }
                        }
                    }
                }
                Rectangle {
                    visible: Services.mediaAvailable; width: contentCol.width; height: 44; radius: Theme.cornerRadius; color: Theme.alpha(Theme.fg, 0.04); border { width: 1; color: Theme.alpha(Theme.fg, 0.2) }
                    Row {
                        anchors { fill: parent; margins: 8 } spacing: 8
                        Column { width: parent.width - transportRow.width - 8; anchors.verticalCenter: parent.verticalCenter; spacing: 1; Text { width: parent.width; textFormat: Text.PlainText; text: Services.mediaTitle; color: Theme.fg; font { family: Theme.fontFamily; pixelSize: 11 } elide: Text.ElideRight } Text { width: parent.width; textFormat: Text.PlainText; text: Services.mediaArtist || Services.mediaIdentity; color: Theme.muted; font { family: Theme.fontFamily; pixelSize: 10 } elide: Text.ElideRight } }
                        Row { id: transportRow; anchors.verticalCenter: parent.verticalCenter; spacing: 4; Repeater { model: [{ icon: "󰒮", act: "prev" }, { icon: Services.mediaPlaying ? "󰏤" : "󰐊", act: "toggle" }, { icon: "󰒭", act: "next" }]; delegate: Rectangle { width: 24; height: 24; radius: Theme.cornerRadius; color: tMouse.containsMouse ? Theme.alpha(Theme.fg, 0.12) : "transparent"; border { width: 1; color: Theme.alpha(Theme.fg, 0.25) } OpticalGlyph { width: 14; height: 14; anchors.centerIn: parent; text: modelData.icon; paintedSize: 11; color: Theme.fg } MouseArea { id: tMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (modelData.act === "prev") Services.mediaPrev(); else if (modelData.act === "toggle") Services.mediaToggle(); else Services.mediaNext() } } } }
                    }
                }
                Row {
                    width: contentCol.width; spacing: 8
                    Repeater { model: [{ label: " Theme: " + Theme.displayName, act: "theme" }, { label: "Wallpaper", act: "wall" }]; delegate: Rectangle { width: index === 0 ? (contentCol.width * 0.62 - 4) : (contentCol.width * 0.38 - 4); height: 26; radius: Theme.cornerRadius; color: Theme.alpha(Theme.fg, actMouse.containsMouse ? 0.08 : 0.04); border { width: 1; color: Theme.alpha(Theme.fg, actMouse.containsMouse ? 0.4 : 0.2) } Text { anchors.centerIn: parent; width: parent.width - 12; horizontalAlignment: Text.AlignHCenter; textFormat: Text.PlainText; text: modelData.label; color: Theme.fg; font { family: Theme.fontFamily; pixelSize: 11 } elide: Text.ElideRight } MouseArea { id: actMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.requestClose(); if (modelData.act === "theme") Services.openThemeMenu(); else Services.openWallpaperMenu(); } } } }
                }
            }
        }
    }
}
