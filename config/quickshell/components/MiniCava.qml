pragma ComponentBehavior: Bound
import QtQuick
import ".."

Item {
    id: root
    property color barColor: Theme.islandBlue
    property real barWidth: 3
    property real barSpacing: 2
    property real barRadius: 1.5
    property real minBarHeight: 3
    property int barCount: 6

    implicitWidth: root.barCount * root.barWidth + Math.max(0, root.barCount - 1) * root.barSpacing
    implicitHeight: 16
    width: implicitWidth
    height: implicitHeight

    Row {
        id: barRow
        anchors.centerIn: parent
        height: root.height
        spacing: root.barSpacing

        Repeater {
            model: root.barCount
            delegate: Item {
                id: slot
                required property int index
                width: root.barWidth
                height: barRow.height

                readonly property real level: {
                    const lvls = Services.cavaLevels;
                    const raw = (lvls && slot.index < lvls.length) ? Number(lvls[slot.index]) : 0;
                    return (Services.cavaActive && isFinite(raw)) ? Math.max(0, Math.min(1, raw)) : 0;
                }

                Rectangle {
                    width: root.barWidth
                    height: Math.max(
                        root.minBarHeight,
                        Math.round(root.minBarHeight + Math.max(0, slot.height - root.minBarHeight) * slot.level)
                    )
                    radius: root.barRadius
                    anchors.centerIn: parent
                    color: root.barColor
                    opacity: 1.0

                    Behavior on height {
                        NumberAnimation {
                            duration: 65
                            easing.type: Easing.OutQuad
                        }
                    }
                }
            }
        }
    }
}
