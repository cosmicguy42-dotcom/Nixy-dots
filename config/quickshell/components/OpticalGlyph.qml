import QtQuick
import ".."

Item {
    id: root
    property string text: ""; property string fontFamily: Theme.fontFamily
    property real fontSize: Theme.iconFont; property real paintedSize: Theme.iconSize; property color color: Theme.fg

    readonly property int renderedFontSize: Math.max(1, Math.round(root.fontSize))
    readonly property bool hasText: root.text !== ""
    readonly property rect ink: hasText ? Qt.rect(m.tightBoundingRect.x / 100, m.tightBoundingRect.y / 100, m.tightBoundingRect.width / 100, m.tightBoundingRect.height / 100) : Qt.rect(0, 0, 1, 1)
    readonly property real tw: Math.max(1, root.ink.width); readonly property real th: Math.max(1, root.ink.height)
    readonly property real paintedScale: (root.paintedSize > 0 && root.width > 0 && root.height > 0) ? Math.min(root.paintedSize, root.width, root.height) / Math.max(tw, th) : 1

    TextMetrics { id: m; font { family: root.fontFamily; pixelSize: root.renderedFontSize * 100 } text: root.hasText ? root.text : "0" }
    Text {
        visible: root.hasText; textFormat: Text.PlainText
        x: root.width / 2 - (root.ink.x + root.tw / 2) * root.paintedScale
        y: root.paintedSize > 0 ? root.height / 2 - (baselineOffset + root.ink.y + root.th / 2) * root.paintedScale : Math.round((root.height - height) / 2)
        text: root.text; color: root.color; font { family: root.fontFamily; pixelSize: root.renderedFontSize }
        transformOrigin: Item.TopLeft; scale: root.paintedScale; renderType: root.paintedSize > 0 ? Text.QtRendering : Text.NativeRendering
        Behavior on color { ColorAnimation { duration: Theme.colorFadeDuration; easing.type: Easing.OutCubic } }
    }
}
