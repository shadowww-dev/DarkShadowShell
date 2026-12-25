import Quickshell
import QtQuick
import QtQuick.Effects

// V8.10: the Depth lock screen (Settings > Idle & Lockscreen > Style). First the face (LockFace.qml): the clock behind the
// person in your wallpaper, the music and the notifications, your name. A key, a click or a swipe up brings the password:
// the picture comes closer and goes soft, your picture and the field rise in its place. Nothing typed for a while: back.
Item {
    id: d
    property var lv: null
    property var pal: null
    readonly property var root: lv ? lv.root : null
    readonly property real k: Math.max(0.6, Math.min(2.4, height / 930))
    readonly property bool sq: LockCtx.sq

    // the way in: the picture settles, the pen writes the clock, the cards slide in one after the other
    property real t: 0
    readonly property bool started: t > 0.03
    visible: started || !Quickshell.env("RICE_LOCK_SHOT")
    NumberAnimation on t { from: 0; to: 1; duration: 1700; running: face.ready || late.over }
    Timer { id: late; property bool over: false; interval: 1200; running: true; onTriggered: over = true }

    // ---------- the password view ----------
    property bool login: false
    property real q: login ? 1 : 0
    Behavior on q { NumberAnimation { duration: 560; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
    readonly property string pass: root ? root.pass : ""
    readonly property string phase: root ? root.phase : "idle"
    function enter() { login = true; back.restart() }
    onPassChanged: { back.restart(); if (pass !== "") { login = true; bump.restart() } }
    onPhaseChanged: { back.restart(); if (phase === "wrong") shakeA.restart() }
    Timer { id: back; interval: 15000; onTriggered: if (d.pass === "" && d.phase !== "checking") d.login = false; else restart() }
    // Enter and the other keys that write nothing bring it too; Esc takes it away again
    function key(k) {
        // Esc: what you typed first, then the view
        if (k === Qt.Key_Escape) { if (!login) return false; if (pass !== "") lv.clearKeys(); else login = false; return true }
        const was = login
        enter()
        return !was && (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)      // it opened the view, nothing more
    }

    // the pointer: a click or a swipe up
    MouseArea {
        id: ma
        anchors.fill: parent; hoverEnabled: true
        property real y0: 0
        onPressed: function(m) { y0 = m.y; if (d.lv) d.lv.activate() }
        onReleased: function(m) { if (!d.login && (y0 - m.y > 40 * d.k || Math.abs(m.y - y0) < 8)) d.enter() }
        onPositionChanged: function(m) { if (width > 0) { face.mx = m.x / width * 2 - 1; face.my = m.y / height * 2 - 1 } }
    }
    LockFace {
        id: face
        anchors.fill: parent
        pal: d.pal
        cfg: d.lv ? d.lv.cfg : ({})
        wall: d.lv ? d.lv.v("wall", "") : ""
        shot: d.lv ? d.lv.v("shot", "") : ""
        cut: d.lv && d.lv.v("depth", true) !== false ? d.lv.v("cut", "") : ""
        hh: d.lv ? d.lv.hh : "10"; mm: d.lv ? d.lv.mm : "22"
        dateText: d.lv ? d.lv.dateText : ""
        weather: d.lv ? d.lv.weather : ""
        player: d.lv && d.lv.first ? d.lv.player : null
        napps: d.lv ? d.lv.napps : []
        user: d.lv ? d.lv.userName : ""
        faceSrc: d.lv && d.lv.v("has_face", false) ? "file://" + Quickshell.env("HOME") + "/.face" : ""
        hasBatt: d.lv ? d.lv.hasBatt : false; battPct: d.lv ? d.lv.battPct : 1
        t: d.t
        q: d.q
        gone: d.lv ? d.lv.gone : 0
        Behavior on mx { SmoothedAnimation { velocity: -1; duration: 500 } }
        Behavior on my { SmoothedAnimation { velocity: -1; duration: 500 } }
        onLogin: d.enter()
        onPower: function(kind) { if (d.lv && !d.lv.isPreview) Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-sys", kind]) }
    }

    // the soft picture: a small copy, blurred once, that fades in over the sharp one
    Image { id: small; anchors.fill: parent; visible: false; source: d.lv && d.lv.v("wall", "") !== "" ? "file://" + d.lv.v("wall", "") : ""
        fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false; sourceSize.width: 480 }
    MultiEffect {
        anchors.fill: parent; source: small; visible: d.q > 0 && small.status === Image.Ready
        blurEnabled: true; blur: 1; blurMax: 64; blurMultiplier: 1.2; brightness: -0.12; saturation: 0.1
        opacity: d.q; scale: 1.06 + 0.05 * d.q
    }
    Rectangle { anchors.fill: parent; color: "black"; opacity: 0.28 * d.q }

    Item {
        id: lg
        anchors.fill: parent
        visible: d.q > 0
        opacity: (1 - (d.lv ? d.lv.gone : 0))
        scale: 1 + 0.06 * (d.lv ? d.lv.gone : 0)
        function part(a, b) { return Math.max(0, Math.min(1, (d.q - a) / (b - a))) }
        Column {
            id: col
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round((parent.height - height) / 2 - 20 * d.k)
            spacing: Math.round(18 * d.k)
            // the time stays, small
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Math.round(14 * d.k)
                opacity: lg.part(0, 0.7)
                Digits { anchors.verticalCenter: parent.verticalCenter; text: d.lv ? d.lv.hh + d.lv.mm : "1022"; look: d.lv ? d.lv.v("d_look", "line") : "line"; size: Math.round(40 * d.k); tall: 1.8; points: 30
                    colA: d.pal ? d.pal.primary : "white"; colB: "white" }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(5 * d.k); height: width; radius: width / 2; color: d.pal ? d.pal.dim : "gray" }
                Text { anchors.verticalCenter: parent.verticalCenter; text: d.lv ? d.lv.dateText : ""; color: "white"; font.family: Fonts.main; font.pixelSize: Math.round(19 * d.k); font.weight: Font.Medium }
            }
            Item { width: 1; height: Math.round(14 * d.k) }
            // you, in your shape: it bumps with every key and turns while the password is checked
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.round(132 * d.k); height: width
                property real b: 0
                SequentialAnimation { id: bump; NumberAnimation { target: ava; property: "b"; to: 1; duration: 60 } NumberAnimation { target: ava; property: "b"; to: 0; duration: 320; easing.type: Easing.OutBack } }
                Item {
                    id: ava
                    property real b: 0
                    anchors.fill: parent
                    scale: (0.7 + 0.3 * lg.part(0.1, 1)) * (1 + 0.045 * b)
                    opacity: lg.part(0.1, 0.8)
                    Blob { id: halo; anchors.centerIn: parent; width: parent.width * 1.14; height: width; kind: Look.shape
                        color: d.phase === "wrong" ? "#ff8a80" : (d.pal ? d.pal.primary : "white"); opacity: d.phase === "checking" || d.phase === "wrong" || d.phase === "done" ? 1 : 0.35
                        Behavior on opacity { NumberAnimation { duration: 240 } } Behavior on color { ColorAnimation { duration: 220 } }
                        RotationAnimator on rotation { from: 0; to: 360; duration: 2600; loops: Animation.Infinite; running: d.phase === "checking" } }
                    ShapeImage { anchors.fill: parent; kind: Look.shape; source: face.faceSrc; empty: d.pal ? d.pal.container : "#333"; fallbackIcon: "person"; fallbackColor: d.pal ? d.pal.inkContainer : "white" }
                }
            }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: d.lv ? d.lv.greet : ""; visible: text !== "" && d.lv.v("greeting", true) !== false; color: "white"; opacity: lg.part(0.2, 0.9)
                font.family: Fonts.main; font.pixelSize: Math.round(25 * d.k); font.weight: Font.DemiBold }
            // the field: it starts as a circle and opens to both sides
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.round(400 * d.k); height: Math.round(64 * d.k)
                property real shake: 0
                id: fieldBox
                transform: Translate { x: fieldBox.shake; y: (1 - lg.part(0.2, 1)) * 40 * d.k }
                SequentialAnimation { id: shakeA
                    NumberAnimation { target: fieldBox; property: "shake"; to: -16; duration: 50 }
                    NumberAnimation { target: fieldBox; property: "shake"; to: 13; duration: 70 }
                    NumberAnimation { target: fieldBox; property: "shake"; to: -8; duration: 70 }
                    NumberAnimation { target: fieldBox; property: "shake"; to: 4; duration: 60 }
                    NumberAnimation { target: fieldBox; property: "shake"; to: 0; duration: 60 } }
                Rectangle {
                    id: field
                    anchors.centerIn: parent
                    height: parent.height
                    // done: it closes again into the round button
                    property real open: d.phase === "done" ? 0 : lg.part(0.25, 1)
                    Behavior on open { enabled: d.phase === "done"; NumberAnimation { duration: 260; easing.type: Easing.InCubic } }
                    width: height + (parent.width - height) * open
                    radius: d.sq ? 0 : height / 2
                    opacity: lg.part(0.15, 0.6)
                    clip: true
                    color: d.phase === "wrong" ? Qt.rgba(1, 0.42, 0.42, 0.26) : (d.pal ? Qt.rgba(d.pal.surface.r, d.pal.surface.g, d.pal.surface.b, 0.52) : "#222")
                    Behavior on color { ColorAnimation { duration: 200 } }
                    // what you typed: a different shape for every letter, in a line that stays in the middle
                    Row {
                        id: dots
                        spacing: Math.round(8 * d.k)
                        anchors.verticalCenter: parent.verticalCenter
                        readonly property int most: Math.floor((fieldBox.width - 110 * d.k) / (28 * d.k))
                        x: Math.round((fieldBox.width - go.width - width) / 2)
                        Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
                        Repeater {
                            model: Math.max(0, Math.min(d.pass.length, dots.most))
                            delegate: Item {
                                id: dot
                                required property int index
                                width: Math.round(20 * d.k); height: width
                                property real p: 0
                                Component.onCompleted: p = 1
                                Behavior on p { NumberAnimation { duration: 460; easing.type: Easing.OutBack; easing.overshoot: 2.2 } }
                                readonly property real bob: d.phase === "checking" ? Math.sin(2 * Math.PI * (field.rip - index * 0.1)) : 0
                                Blob { anchors.fill: parent; kind: ["cookie6", "clover", "verysunny", "pentagon", "heart", "flower", "circle", "puffy"][dot.index % 8]
                                    color: dot.index % 3 === 1 ? "white" : (d.pal ? d.pal.primary : "white"); scale: 0.1 + 0.9 * dot.p; rotation: (1 - dot.p) * -140
                                    transform: Translate { y: -5 * d.k * Math.max(0, dot.bob) } }
                            }
                        }
                    }
                    property real rip: 0
                    NumberAnimation on rip { from: 0; to: 1; duration: 1000; loops: Animation.Infinite; running: d.phase === "checking" }
                    Text { anchors.verticalCenter: parent.verticalCenter; x: Math.round((fieldBox.width - go.width - width) / 2); visible: d.pass === "" && d.phase !== "done"; opacity: lg.part(0.7, 1)
                        text: d.lv ? d.lv.hint() : ""; color: d.pal ? d.pal.dim : "gray"; font.family: Fonts.main; font.pixelSize: Math.round(16 * d.k) }
                    Rectangle {
                        id: go
                        anchors.right: parent.right; anchors.rightMargin: Math.round(7 * d.k); anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(50 * d.k); height: width; radius: d.sq ? 0 : (d.pass !== "" || d.phase === "done" ? width / 2 : Math.round(17 * d.k))
                        Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                        color: d.phase === "wrong" ? "#ff8a80" : (d.pass !== "" || d.phase === "done" ? (d.pal ? d.pal.primary : "white") : (d.pal ? d.pal.card : "#333"))
                        Behavior on color { ColorAnimation { duration: 200 } }
                        MIcon { anchors.centerIn: parent; size: Math.round(24 * d.k); name: d.phase === "done" ? "lock_open" : (d.pass !== "" ? "arrow_forward" : "lock"); glyph: ""
                            color: d.pass !== "" || d.phase === "done" || d.phase === "wrong" ? (d.pal ? d.pal.inkPrimary : "black") : (d.pal ? d.pal.fg : "white") }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (d.root) d.root.submit() }
                    }
                }
            }
            Text { anchors.horizontalCenter: parent.horizontalCenter; opacity: lg.part(0.7, 1) * (msg ? 1 : 0.6)
                readonly property bool msg: !!d.root && d.root.msg !== "" && d.phase !== "checking"
                text: msg ? d.root.msg : Tr.t("Esc goes back"); color: msg ? "#ff8a80" : "white"; font.family: Fonts.main; font.pixelSize: Math.round(14 * d.k) }
        }
    }
}
