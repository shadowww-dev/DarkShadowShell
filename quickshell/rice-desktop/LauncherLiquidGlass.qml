import Quickshell
import Quickshell.Wayland
import QtQuick

FocusScope {
    id: lg
    property var ln: null
    property var pal: null
    anchors.fill: parent
    focus: true

    readonly property bool liveBackdrop: Wm.umbriel && Quickshell.env("RICE_UMBRIEL_LAYER_GLASS") === "1"
    readonly property alias backdropRegion: blurMask

    Region { id: blurMask }
    Component { id: strip; Region {} }

    property var regionPool: []
    property string regionKey: ""

    function updateBackdropRegion() {
        if (!liveBackdrop) return
        const box = metaballShader.uMainBox
        const radius = metaballShader.uMainRadius
        const key = t <= 0.001 ? "closed" : [box.x, box.y, box.z, box.w, radius, width, height]
            .map(value => Math.round(value * 2)).join(",")
        if (key === regionKey) return
        regionKey = key

        const rectangles = []
        const top = Math.max(0, Math.ceil(box.y - box.w - 0.5))
        const bottom = Math.min(height, Math.ceil(box.y + box.w - 0.5))
        let previous = null
        for (let y = top; t > 0.001 && y < bottom; y++) {
            const dy = Math.max(0, Math.abs(y + 0.5 - box.y) - box.w + radius)
            if (dy >= radius) continue
            const halfWidth = box.z - radius + Math.sqrt(radius * radius - dy * dy)
            const left = Math.max(0, Math.ceil(box.x - halfWidth - 0.5))
            const right = Math.min(width, Math.ceil(box.x + halfWidth - 0.5))
            if (left >= right) continue
            if (previous && previous.x === left && previous.width === right - left &&
                previous.y + previous.height === y) {
                previous.height++
            } else {
                previous = { x: left, y: y, width: right - left, height: 1 }
                rectangles.push(previous)
            }
        }

        const pool = regionPool
        const next = rectangles.map((rect, index) => {
            const region = pool[index] || (pool[index] = strip.createObject(lg))
            region.x = rect.x
            region.y = rect.y
            region.width = rect.width
            region.height = rect.height
            return region
        })
        blurMask.regions = next
        blurMask.changed()
    }

    onTChanged: Qt.callLater(updateBackdropRegion)
    onCenterXChanged: Qt.callLater(updateBackdropRegion)
    onTopYChanged: Qt.callLater(updateBackdropRegion)
    onTotalCardHChanged: Qt.callLater(updateBackdropRegion)
    onWidthChanged: Qt.callLater(updateBackdropRegion)
    onHeightChanged: Qt.callLater(updateBackdropRegion)

    readonly property alias card: hitBox
    readonly property alias input: searchInput

    readonly property real cw: 680
    readonly property real fullMax: 520

    property real dragOffsetX: 0
    property real dragOffsetY: 0
    property bool lowPower: !!(ln && ln.rs && ln.rs.low_power)
    readonly property bool hasResults: !!ln && !!ln.results && ln.results.length > 0 && ln.query.trim().length > 0

    property real t: 0
    NumberAnimation {
        id: openAnim
        target: lg
        property: "t"
        duration: 460
        easing.type: Easing.OutBack
        easing.overshoot: 1.35
    }
    NumberAnimation {
        id: closeAnim
        target: lg
        property: "t"
        duration: 240
        easing.type: Easing.InCubic
    }

    Connections {
        target: ln

     function onOpenChanged() {
         if (ln.open) {
             lg.forceActiveFocus()
             searchInput.forceActiveFocus()
             lg.dragOffsetX = 0
             lg.dragOffsetY = 0
             closeAnim.stop()
             openAnim.to = 1.0
             openAnim.start()
             searchInput.text = ""
             ln.query = ""
             if (typeof ln.recompute === "function") ln.recompute()
             if (!lg.liveBackdrop) bgReloadTimer.restart()
             focusTimer.restart()
         } else {
             openAnim.stop()
             closeAnim.to = 0.0
             closeAnim.start()
         }
     }
      }


    Timer {
        id: bgReloadTimer
        interval: 25
        onTriggered: {
            bgCapture.source = ""
            bgCapture.source = "file:///tmp/rice-launcher-bg.png"
        }
    }

    Timer {
        id: focusTimer
        interval: 10
        repeat: true
        property int tries: 0
        onTriggered: {
            searchInput.forceActiveFocus()
            tries++
            if (tries >= 8 || searchInput.activeFocus) {
                tries = 0
                stop()

            }
        }
    }


    function reset() {
        if (resultsList) resultsList.positionViewAtBeginning()
    }
    function follow() {
        if (resultsList && ln) resultsList.positionViewAtIndex(ln.cur, ListView.Contain)
    }

    readonly property int visibleRows: hasResults ? Math.min(6, ln.results.length) : 0
    readonly property real listHeight: visibleRows > 0 ? (visibleRows * 54 + 16) : 0
    property real smoothListH: listHeight
    Behavior on smoothListH {
        NumberAnimation { duration: 280; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
    }

    readonly property real basePillH: Math.min(64, rowWidth / 8)
    readonly property real totalCardH: basePillH + smoothListH

    readonly property real rowWidth: Math.min(620, Math.max(1, width - 32))
    readonly property real openScale: Math.max(0.01, Math.min(1, t))
    readonly property real rowLeft: centerX - rowWidth * openScale / 2
    readonly property real rowRight: rowLeft + rowWidth * openScale
    readonly property real pillWidth: rowRight - rowLeft
    readonly property real centerX: width * 0.5 + dragOffsetX
    readonly property real topY: Math.max(16, Math.min(height - totalCardH - 16,
        (height - basePillH) * 0.5 + dragOffsetY))

    Image {
        id: bgCapture
        anchors.fill: parent
        fillMode: Image.Stretch
        opacity: 0.01
        layer.enabled: true
        cache: false
        asynchronous: false
        source: ""
    }
    ShaderEffect {
        id: metaballShader
        x: Math.floor(lg.rowLeft - 2)
        y: Math.floor(lg.topY - 2)
        width: Math.ceil(lg.rowRight + 2) - x
        height: Math.ceil(lg.topY + curCardH + 2) - y
        visible: lg.t > 0.001
        fragmentShader: Qt.resolvedUrl("shaders/liquid_metaball.frag.qsb")

        readonly property vector2d uSize: Qt.vector2d(lg.width, lg.height)
        readonly property vector2d uOrigin: Qt.vector2d(x, y)
        readonly property vector2d uExtent: Qt.vector2d(width, height)
        readonly property real scaleT: lg.openScale
        readonly property real curCardH: lg.totalCardH * scaleT
        readonly property vector4d uMainBox: Qt.vector4d(
            lg.rowLeft + lg.pillWidth * 0.5,
            lg.topY + curCardH * 0.5,
            lg.pillWidth * 0.5,
            curCardH * 0.5
        )
        readonly property real uMainRadius: lg.basePillH * 0.5 * scaleT

        readonly property vector4d uOrb1: Qt.vector4d(0, 0, 0, 0)
        readonly property vector4d uOrb2: Qt.vector4d(0, 0, 0, 0)
        readonly property vector4d uOrb3: Qt.vector4d(0, 0, 0, 0)
        readonly property vector4d uOrb4: Qt.vector4d(0, 0, 0, 0)

        readonly property color uTintColor: ln ? ln.col(ln.th.bg, 0.22) : Qt.rgba(0.9, 0.94, 1.0, 0.22)
        readonly property color uAccentColor: ln ? ln.col(ln.th.sel, 1.0) : Qt.rgba(0.5, 0.75, 1.0, 1.0)
        readonly property real uOpenProgress: lg.t
        readonly property variant uBgTex: bgCapture
        opacity: lg.liveBackdrop ? 0.24 : 1
        readonly property real uHasBg: bgCapture.status === Image.Ready ? 1.0 : 0.0
        readonly property real uLowPower: lg.lowPower ? 1.0 : 0.0
    }

    Item {
        id: hitBox
        z: 2
        x: lg.rowLeft
        y: lg.topY
        width: lg.pillWidth
        height: lg.totalCardH * Math.max(0.01, lg.t)


        MIcon {
            x: 22
            y: (lg.basePillH - height) * 0.5
            size: 20
            name: "search"
            glyph: "\uf002"
            color: ln ? ln.col(ln.th.fg, 0.85) : "#ffffff"
            opacity: Math.max(0, (lg.t - 0.3) / 0.7)
        }

        TextInput {
            id: searchInput
            x: 52
            y: (lg.basePillH - height) * 0.5
            width: Math.max(10, hitBox.width - x - 22)
            color: ln ? ln.col(ln.th.fg) : "#ffffff"
            font.family: ln ? ln.ff : "sans-serif"
            font.pixelSize: 18
            font.weight: Font.Medium
            clip: true
            focus: true
            selectByMouse: true
            opacity: Math.max(0, (lg.t - 0.25) / 0.75)

            onTextChanged: {
                if (!ln) return
                ln.query = text
                   ln.cur = 0
            }

            Keys.onEscapePressed: if (ln) ln.hide()
            Keys.onDownPressed: if (lg.hasResults) ln.cur = (ln.cur + 1) % ln.results.length
            Keys.onUpPressed: if (lg.hasResults) ln.cur = (ln.cur - 1 + ln.results.length) % ln.results.length
            Keys.onTabPressed: if (lg.hasResults) ln.cur = (ln.cur + 1) % ln.results.length
            Keys.onReturnPressed: if (lg.hasResults && ln.cur < ln.results.length) ln.activate(ln.results[ln.cur])

            Text {
                anchors.fill: parent
                text: "Search apps, files, and actions…"
                color: ln ? ln.col(ln.th.fg, 0.55) : "#cccccc"
                font: parent.font
                visible: parent.text.length === 0
            }
        }

        ListView {
            id: resultsList
            x: 14
            y: lg.basePillH + 4
            width: Math.max(10, hitBox.width - 28)
            height: Math.max(0, lg.smoothListH - 12)
            visible: height > 10 && lg.t > 0.5
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: lg.hasResults ? ln.results : []
            currentIndex: ln ? ln.cur : 0
            highlightFollowsCurrentItem: false

            highlight: Rectangle {
                readonly property Item it: resultsList.currentItem
                width: resultsList.width
                height: 48
                radius: 24
                y: it ? it.y + 3 : 0
                color: ln ? ln.col(ln.th.sel, 0.32) : Qt.rgba(1, 1, 1, 0.25)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.45)
                Behavior on y {
                    NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
                }
            }

            delegate: Item {
                id: rowItem
                required property var modelData
                required property int index
                width: resultsList.width
                height: 54

                AppIcon {
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    size: 34
                    visible: rowItem.modelData.kind === "app" || rowItem.modelData.kind === "file"
                    name: rowItem.modelData.kind === "file"
                        ? (rowItem.modelData.dir ? "folder" : ln.fileIcon(rowItem.modelData))
                        : (rowItem.modelData.icon || "")
                    keys: rowItem.modelData.id ? [rowItem.modelData.id, rowItem.modelData.name] : []
                    look: ln ? ln.iLook : ""
                    shape: ln ? ln.iShape : ""
                    colors: lg.pal
                }

                MIcon {
                    x: 12
                    width: 34
                    anchors.verticalCenter: parent.verticalCenter
                    size: 22
                    visible: rowItem.modelData.kind !== "app" && rowItem.modelData.kind !== "file"
                    name: rowItem.modelData.sym ||
                        ({ calc: "calculate", emoji: "mood", web: "travel_explore" })[rowItem.modelData.kind] || "bolt"
                    glyph: "\uf0e7"
                    color: ln ? ln.col(ln.th.fg, 0.85) : "#ffffff"
                }

                Column {
                    x: 56
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 72
                    spacing: 1

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: rowItem.modelData ? (rowItem.modelData.name || "") : ""
                        color: ln ? ln.col(ln.th.fg) : "#ffffff"
                        font.family: ln ? ln.ff : "sans-serif"
                        font.pixelSize: 14
                        font.weight: index === (ln ? ln.cur : 0) ? Font.DemiBold : Font.Medium
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        visible: text.length > 0
                        text: {
                            const row = rowItem.modelData
                            const kind = ({ app: "App", file: row.dir ? "Folder" : "File", do: "Action" })[row.kind]
                            const detail = row.sub || row.desc || ""
                            return kind ? (detail ? kind + "  ·  " + detail : kind) : detail
                        }
color: ln ? ln.col(ln.th.fg, 0.65) : "#bbbbbb"
font.family: ln ? ln.ff : "sans-serif"
font.pixelSize: 11
}
}
MouseArea {
anchors.fill: parent
hoverEnabled: true
cursorShape: Qt.PointingHandCursor
onEntered: if (ln) ln.cur = rowItem.index
onClicked: if (ln) ln.activate(rowItem.modelData)
}
}
}
}
    MouseArea {
        id: launcherPointer
        z: 10
        x: lg.rowLeft
        y: hitBox.y
        width: lg.rowRight - lg.rowLeft
        height: hitBox.height
        enabled: !!lg.ln && lg.ln.open
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        preventStealing: true

        property point pressPosition
        property point initialOffset

        onPressed: function(mouse) {
            mouse.accepted = (mouse.modifiers & Qt.MetaModifier) !== 0
            if (mouse.accepted) {
                pressPosition = mapToItem(lg, mouse.x, mouse.y)
                initialOffset = Qt.point(lg.dragOffsetX, lg.dragOffsetY)
            }
        }

        onPositionChanged: function(mouse) {
            if (!pressed) return
            const position = mapToItem(lg, mouse.x, mouse.y)
            lg.dragOffsetX = initialOffset.x + position.x - pressPosition.x
            lg.dragOffsetY = initialOffset.y + position.y - pressPosition.y
        }
    }
}
