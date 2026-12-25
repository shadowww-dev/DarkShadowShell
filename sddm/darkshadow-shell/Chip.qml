import QtQuick

// A round button with a small picture and a word (the desktop, the keyboard).
Rectangle {
    id: ch
    required property var root
    property string glyph: ""
    property string label: ""
    signal hit()
    height: Math.round(46 * ch.root.k); width: cr.implicitWidth + Math.round(34 * ch.root.k); radius: cm.pressed ? Math.round(14 * ch.root.k) : height / 2
    Behavior on radius { NumberAnimation { duration: 180 } }
    color: ch.root.alpha(cm.containsMouse ? ch.root.highest : ch.root.high, 0.86); Behavior on color { ColorAnimation { duration: 140 } }
    Row { id: cr; anchors.centerIn: parent; spacing: Math.round(9 * ch.root.k)
        Glyph { anchors.verticalCenter: parent.verticalCenter; width: Math.round(19 * ch.root.k); height: width; kind: ch.glyph; color: ch.root.primary }
        Text { anchors.verticalCenter: parent.verticalCenter; text: ch.label; color: ch.root.fg; font.family: ch.root.fontName; font.pixelSize: Math.round(14 * ch.root.k); font.weight: Font.Medium } }
    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ch.hit() }
}
