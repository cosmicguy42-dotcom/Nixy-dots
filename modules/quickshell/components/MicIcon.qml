import QtQuick
import ".."

// Microphone status icon: visible ONLY when muted (󰍭 Theme.urgent) or actively recording (󰍬 Theme.green)
BarIconButton {
    id: root

    visible: Services.micMuted || Services.micRecording
    text: Services.micMuted ? "󰍭" : "󰍬"
    iconColor: Services.micMuted ? Theme.urgent : Theme.green

    tooltipText: Services.micMuted
        ? "Microphone: Muted\nClick to unmute"
        : "Microphone: Active (Capturing)\nClick to mute"

    onLeftClicked: Services.toggleMicMute()
    onRightClicked: Services.toggleMicMute()
}
