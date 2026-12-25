import QtQuick
import ".."

// Subtle active-only indicators beside the Center Clock (matching upstream omarchy.indicators):
// - Screen recording indicator (pulsing red 󰻂 when recording)
// - Media indicator (subtle 󰎈 icon-only when MPRIS is actively playing; track info in tooltip)
Row {
    id: root

    property var parentBarWindow: null

    height: Theme.barHeight
    spacing: 0

    // Screen-recording indicator (only visible when recording)
    BarIconButton {
        id: recBtn
        visible: Services.screenRecordingActive
        slotWidth: Theme.statusSlot
        text: "󰻂"
        iconColor: Theme.urgent
        parentBarWindow: root.parentBarWindow
        tooltipText: "Screen recording active"

        SequentialAnimation on opacity {
            running: Services.screenRecordingActive
            loops: Animation.Infinite
            NumberAnimation { from: 1.0; to: 0.35; duration: 750; easing.type: Easing.InOutSine }
            NumberAnimation { from: 0.35; to: 1.0; duration: 750; easing.type: Easing.InOutSine }
        }
    }

    // Subtle media-playing indicator (only visible when media is playing; zero text clutter)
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
