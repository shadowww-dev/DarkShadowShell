import QtQuick

// Frosted glass without a shader: the piece of the soft wallpaper that lies under this shape, drawn with round corners, a tint
// over it and a fine light edge. px, py: where the shape is on the screen (whole x tall).
Item {
    id: g
    property string soft: ""
    property real whole: 1920
    property real tall: 1080
    property real px: 0
    property real py: 0
    property real r: 20
    property color tint: "#222222"
    property real a: 0.5
    anchors.fill: parent
    Image { id: im; visible: false; source: g.soft; asynchronous: true; onStatusChanged: if (status === Image.Ready) cv.get() }
    Canvas {
        id: cv
        anchors.fill: parent
        visible: im.status === Image.Ready
        readonly property var key: [width, height, g.px, g.py, g.r, im.status, g.whole, g.tall]
        onKeyChanged: requestPaint()
        function get() { if (!available) return; if (isImageLoaded(g.soft)) requestPaint(); else loadImage(g.soft) }
        onImageLoaded: requestPaint()
        Component.onCompleted: if (im.status === Image.Ready) get()
        onAvailableChanged: if (available && im.status === Image.Ready) get()
        onPaint: {
            const c = getContext("2d"); c.reset()
            if (im.status !== Image.Ready || !isImageLoaded(g.soft) || width < 2 || height < 2) return
            // the picture fills the screen (a part of it is cut off at two sides)
            const f = Math.max(g.whole / im.implicitWidth, g.tall / im.implicitHeight)
            const ox = (g.whole - im.implicitWidth * f) / 2, oy = (g.tall - im.implicitHeight * f) / 2
            const r = Math.min(g.r, width / 2, height / 2)
            c.beginPath(); c.moveTo(r, 0); c.arcTo(width, 0, width, height, r); c.arcTo(width, height, 0, height, r); c.arcTo(0, height, 0, 0, r); c.arcTo(0, 0, width, 0, r); c.closePath(); c.clip()
            const sx = Math.max(0, (g.px - ox) / f), sy = Math.max(0, (g.py - oy) / f)
            c.drawImage(g.soft, sx, sy, Math.min(im.implicitWidth - sx, width / f), Math.min(im.implicitHeight - sy, height / f), 0, 0, width, height)
        }
    }
    Rectangle { anchors.fill: parent; radius: g.r; color: Qt.rgba(g.tint.r, g.tint.g, g.tint.b, cv.visible ? g.a : 0.86); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.1) }
}
