import QtQuick
import Quickshell

Item {
    id: glass

    property color surfaceColor: "#151922"
    property color accentColor: "#b9d1ff"
    readonly property real scaleFactor: width / 720
    readonly property QtObject blurRegion: blurMask
    property bool maskReady: false

    readonly property vector4d body: Qt.vector4d(294, 172, 270, 125)
    readonly property real bodyRadius: 100
    readonly property vector3d firstDrop: Qt.vector3d(587, 148, 48)
    readonly property vector3d secondDrop: Qt.vector3d(660, 117, 33)
    readonly property vector3d thirdDrop: Qt.vector3d(657, 211, 31)
    readonly property real blendWidth: 42

    // The same distance field as glass.frag, sampled to make a Wayland region.
    function smoothUnion(left, right) {
        const blend = Math.max(glass.blendWidth - Math.abs(left - right), 0) / glass.blendWidth
        return Math.min(left, right) - glass.blendWidth * blend * blend / 4
    }

    function circleDistance(x, y, circle) {
        return Math.hypot(x - circle.x, y - circle.y) - circle.z
    }

    function shapeDistance(x, y) {
        const qx = Math.abs(x - glass.body.x) - glass.body.z + glass.bodyRadius
        const qy = Math.abs(y - glass.body.y) - glass.body.w + glass.bodyRadius
        const box = Math.hypot(Math.max(qx, 0), Math.max(qy, 0))
            + Math.min(Math.max(qx, qy), 0) - glass.bodyRadius
        const joined = glass.smoothUnion(box, glass.circleDistance(x, y, glass.firstDrop))
        const cluster = glass.smoothUnion(joined, glass.circleDistance(x, y, glass.secondDrop))
        return glass.smoothUnion(cluster, glass.circleDistance(x, y, glass.thirdDrop))
    }

    function rebuildMask() {
        if (glass.scaleFactor <= 0 || glass.height <= 0)
            return

        const rectangles = []
        const previous = new Map()
        const widthInPixels = Math.floor(glass.width)
        const heightInPixels = Math.floor(glass.height)
        const scale = glass.scaleFactor
        const inset = 1 / scale

        // Collect horizontal runs, then combine equal runs on neighbouring rows.
        // Inset the mask by a pixel to keep blur inside the antialiased edge.
        for (let y = 0; y < heightInPixels; ++y) {
            let start = -1
            for (let x = 0; x <= widthInPixels; ++x) {
                if (x < widthInPixels && glass.shapeDistance((x + 0.5) / scale, (y + 0.5) / scale) < -inset) {
                    if (start === -1)
                        start = x
                    continue
                }

                if (start !== -1) {
                    const key = start + ":" + x
                    const rectangle = previous.get(key)
                    if (rectangle && rectangle.y + rectangle.height === y) {
                        ++rectangle.height
                    } else {
                        const next = { x: start, y: y, width: x - start, height: 1 }
                        rectangles.push(next)
                        previous.set(key, next)
                    }
                    start = -1
                }
            }
        }

        const old = Array.from(blurMask.regions)
        blurMask.regions = rectangles.map(rectangle => strip.createObject(glass, rectangle))
        blurMask.changed()
        glass.maskReady = true
        for (const region of old)
            region.destroy()
    }

    Region { id: blurMask }
    Component { id: strip; Region { } }

    onWidthChanged: Qt.callLater(rebuildMask)
    onHeightChanged: Qt.callLater(rebuildMask)
    Component.onCompleted: Qt.callLater(rebuildMask)

    ShaderEffect {
        anchors.fill: parent
        property vector4d body: glass.body
        property vector3d firstDrop: glass.firstDrop
        property vector3d secondDrop: glass.secondDrop
        property vector3d thirdDrop: glass.thirdDrop
        property real bodyRadius: glass.bodyRadius
        property real blendWidth: glass.blendWidth
        property color tint: glass.surfaceColor
        property color accent: glass.accentColor
        property real antialias: 0.8 / Math.max(glass.scaleFactor, 0.01)
        fragmentShader: Qt.resolvedUrl("glass.frag.qsb")
    }
}
