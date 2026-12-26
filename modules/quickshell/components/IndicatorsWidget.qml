import QtQuick
import ".."

// Subtle active-only indicators beside the Center Clock (hidden at rest, clickable to toggle/stop):
// - Screen Recording: 󰻂 pulsing Theme.urgent -> omarchy-screenrecord
// - Stay Awake:        Theme.accent         -> omarchy-toggle-idle
// - Nightlight:       󰔎 Theme.yellow         -> omarchy-toggle-nightlight
// - Do Not Disturb:   󰂛 Theme.accent_alt     -> omarchy-toggle-dnd
// - Media Playing:    󰎈 Theme.fg             -> MPRIS controls
Row {
    id: root

    property var parentBarWindow: null

    height: Theme.barHeight
    spacing: 0

    BarIconButton {
        id: recBtn
        visible: Services.screenRecordingActive
        slotWidth: Theme.statusSlot
        text: "󰻂"
        iconColor: Theme.urgent
        parentBarWindow: root.parentBarWindow
        tooltipText: "Screen recording active\nClick to stop recording"
        onLeftClicked: Services.toggleScreenRecord()

        SequentialAnimation on opacity {
            running: Services.screenRecordingActive
            loops: Animation.Infinite
            NumberAnimation { from: 1.0; to: 0.35; duration: 750; easing.type: Easing.InOutSine }
            NumberAnimation { from: 0.35; to: 1.0; duration: 750; easing.type: Easing.InOutSine }
        }
    }

    BarIconButton {
        visible: Services.stayAwakeActive
        slotWidth: Theme.statusSlot
        text: ""
        iconColor: Theme.accent
        parentBarWindow: root.parentBarWindow
        tooltipText: "Stay Awake: Active (Idle lock inhibited)\nClick to disable"
        onLeftClicked: Services.toggleStayAwake()
    }

    BarIconButton {
        visible: Services.nightlightActive
        slotWidth: Theme.statusSlot
        text: "󰔎"
        iconColor: Theme.yellow
        parentBarWindow: root.parentBarWindow
        tooltipText: "Nightlight: Warm (4000K)\nClick to disable"
        onLeftClicked: Services.toggleNightlight()
    }

    BarIconButton {
        visible: Services.dndActive
        slotWidth: Theme.statusSlot
        text: "󰂛"
        iconColor: Theme.accent_alt
        parentBarWindow: root.parentBarWindow
        tooltipText: "Do Not Disturb: Notifications paused\nClick to resume"
        onLeftClicked: Services.toggleDnd()
    }

    BarIconButton {
        visible: Services.mediaPlaying
        slotWidth: Theme.statusSlot
        text: "󰎈"
        iconColor: Theme.fg
        parentBarWindow: root.parentBarWindow
        tooltipText: {
            if (!Services.mediaPlaying) return "";
            let t = Services.mediaTitle || "Playing";
            if (Services.mediaArtist !== "") t = Services.mediaArtist + " — " + t;
            if (Services.mediaIdentity !== "") t += "\nPlayer: " + Services.mediaIdentity;
            t += "\nLeft: Pause · Right: Next · Middle: Prev";
            return t;
        }
        onLeftClicked: Services.mediaToggle()
        onRightClicked: Services.mediaNext()
        onMiddleClicked: Services.mediaPrev()
    }
}
