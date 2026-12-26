import QtQuick
import ".."

BarIconButton {
    visible: Services.micMuted || Services.micRecording
    text: Services.micMuted ? "󰍭" : "󰍬"
    iconColor: Services.micMuted ? Theme.urgent : Theme.green
    tooltipText: Services.micMuted ? "Microphone: Muted\nClick to unmute" : "Microphone: Active (Capturing)\nClick to mute"
    onLeftClicked: Services.toggleMicMute()
    onRightClicked: Services.toggleMicMute()
}
