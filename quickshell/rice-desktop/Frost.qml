import QtQuick
import QtQuick.Effects

// V8.20: frosted glass on the lock screen, where no compositor blurs for us: the piece of a small blurred copy of the wallpaper
// (soft) that lies under this shape, a tint over it and a fine light edge. px, py: where the shape is on the whole picture.
Item {
    id: fr
    property Item soft: null
    property bool ready: false
    property real whole: 1920               // how wide the whole picture is (soft is a small one)
    property real px: 0
    property real py: 0
    property real r: 20
    property color tint: "#222222"
    property real a: 0.5                    // how strong the tint is over the glass
    property real alone: 0.86               // ... and without a picture to blur
    anchors.fill: parent
    readonly property real s: soft && whole > 0 ? soft.width / whole : 1
    Rectangle { id: fm; anchors.fill: parent; visible: false; layer.enabled: true; radius: fr.r }
    ShaderEffectSource { id: fs; anchors.fill: parent; visible: false; sourceItem: fr.soft; sourceRect: Qt.rect(fr.px * fr.s, fr.py * fr.s, Math.max(1, fr.width * fr.s), Math.max(1, fr.height * fr.s)) }
    MultiEffect { visible: fr.ready; anchors.fill: parent; source: fs; maskEnabled: true; maskSource: fm; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
    Rectangle { anchors.fill: parent; radius: fr.r; color: Qt.rgba(fr.tint.r, fr.tint.g, fr.tint.b, fr.ready ? fr.a : fr.alone); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.1) }
}
