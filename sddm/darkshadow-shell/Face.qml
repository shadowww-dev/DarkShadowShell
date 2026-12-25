import QtQuick

// A person's picture inside your shape; without one the first letter of the name on your color.
Item {
    id: f
    property string kind: "cookie"
    property var tries: []                 // pictures to try, one after the other
    property string letter: "?"
    property color back: "#374863"
    property color ink: "#d6e3ff"
    property string family: ""
    property int at: 0
    readonly property string src: at < tries.length ? (String(tries[at]).indexOf("/") === 0 ? "file://" + tries[at] : String(tries[at])) : ""
    readonly property bool ok: im.status === Image.Ready
    onTriesChanged: at = 0
    Blob { id: sh; anchors.fill: parent; kind: f.kind; color: f.back }
    Image { id: im; visible: false; source: f.src; asynchronous: true; onStatusChanged: { if (status === Image.Error && f.at < f.tries.length) f.at++; else if (status === Image.Ready) cv.get() } }
    Canvas {
        id: cv
        anchors.fill: parent; visible: f.ok
        onWidthChanged: requestPaint()
        // (a canvas draws a picture it has loaded itself, by its address)
        function get() { if (!available) return; if (isImageLoaded(f.src)) requestPaint(); else loadImage(f.src) }
        onImageLoaded: requestPaint()
        Component.onCompleted: if (f.ok) get()
        onAvailableChanged: if (available && f.ok) get()
        onPaint: {
            const c = getContext("2d"); c.reset()
            if (!f.ok || width < 2 || !isImageLoaded(f.src)) return
            sh.trace(c, width, height, 1); c.clip()
            const w = im.implicitWidth, h = im.implicitHeight, s = Math.min(w, h)
            c.drawImage(f.src, (w - s) / 2, (h - s) / 2, s, s, 0, 0, width, height)
        }
    }
    Text { visible: !f.ok; anchors.centerIn: parent; text: f.letter; color: f.ink; font.family: f.family; font.pixelSize: Math.max(8, Math.round(f.width * 0.42)); font.weight: Font.DemiBold }
}
