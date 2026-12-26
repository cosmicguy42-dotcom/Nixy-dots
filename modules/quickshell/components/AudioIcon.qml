import QtQuick
import ".."

// Upstream Omarchy Audio icon ( /  /  / muted ; scroll ±1%, click -> pavucontrol, right-click mute)
BarIconButton {
    id: root

    text: {
        if (Services.volumeMuted || Services.volumePercent === 0) return "";
        if (Services.volumePercent >= 67) return "";
        if (Services.volumePercent >= 34) return "";
        return "";
    }

    dimmed: Services.volumeMuted

    tooltipText: (Services.volumeMuted ? "Muted" : ("Playing at " + Services.volumePercent + "%"))
        + "\n" + Services.audioSinkDescription

    onLeftClicked: Services.openAudioMixer()
    onRightClicked: Services.toggleMute()
    onMiddleClicked: Services.toggleMute()
    onScrolled: function(deltaY) {
        Services.adjustVolume(deltaY > 0 ? 1 : -1);
    }
}
