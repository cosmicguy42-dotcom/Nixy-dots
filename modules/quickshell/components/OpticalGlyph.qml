import QtQuick
import ".."

// Upstream Omarchy optical glyph normalizer (from shell/Ui/OpticalGlyph.qml):
// Measures glyph ink bounds at 100x scale and centers + scales the glyph to
// a crisp uniform paintedSize inside its slot.
Item {
    id: root

    property string text: ""
    property string fontFamily: Theme.fontFamily
    property real fontSize: Theme.iconFont
    property real paintedSize: Theme.iconSize
    property color color: Theme.fg

    readonly property int renderedFontSize: Math.max(1, Math.round(root.fontSize))
    readonly property int metricsScale: 100
    readonly property bool hasText: root.text !== ""

    readonly property rect ink: hasText
        ? Qt.rect(
            glyphMetrics.tightBoundingRect.x / metricsScale,
            glyphMetrics.tightBoundingRect.y / metricsScale,
            glyphMetrics.tightBoundingRect.width / metricsScale,
            glyphMetrics.tightBoundingRect.height / metricsScale
          )
        : Qt.rect(0, 0, 1, 1)

    readonly property real tightWidth: Math.max(1, root.ink.width)
    readonly property real tightHeight: Math.max(1, root.ink.height)
    readonly property real paintedScale: (root.paintedSize > 0 && root.width > 0 && root.height > 0)
        ? Math.min(root.paintedSize, root.width, root.height) / Math.max(tightWidth, tightHeight)
        : 1

    TextMetrics {
        id: glyphMetrics
        font.family: root.fontFamily
        font.pixelSize: root.renderedFontSize * root.metricsScale
        text: root.hasText ? root.text : "0"
    }

    Text {
        id: glyph
        visible: root.hasText
        textFormat: Text.PlainText
        x: root.width / 2 - (root.ink.x + root.tightWidth / 2) * root.paintedScale
        y: root.paintedSize > 0
            ? root.height / 2 - (baselineOffset + root.ink.y + root.tightHeight / 2) * root.paintedScale
            : Math.round((root.height - height) / 2)
        text: root.text
        color: root.color
        font.family: root.fontFamily
        font.pixelSize: root.renderedFontSize
        transformOrigin: Item.TopLeft
        scale: root.paintedScale
        renderType: root.paintedSize > 0 ? Text.QtRendering : Text.NativeRendering

        Behavior on color {
            ColorAnimation { duration: Theme.colorFadeDuration; easing.type: Easing.OutCubic }
        }
    }
}
