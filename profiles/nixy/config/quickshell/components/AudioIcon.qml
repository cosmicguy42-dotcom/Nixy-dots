import QtQuick
import ".."

BarIconButton {
    text: (Services.volumeMuted || Services.volumePercent === 0) ? "" : (Services.volumePercent >= 67 ? "" : (Services.volumePercent >= 34 ? "" : ""))
    dimmed: Services.volumeMuted
    tooltipText: (Services.volumeMuted ? "Muted" : ("Playing at " + Services.volumePercent + "%")) + "\n" + Services.audioSinkDescription
    onLeftClicked: Services.openAudioMixer()
    onRightClicked: Services.toggleMute()
    onMiddleClicked: Services.toggleMute()
    onScrolled: function(deltaY) { Services.adjustVolume(deltaY > 0 ? 1 : -1); }
}
