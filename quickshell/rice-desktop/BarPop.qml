import Quickshell
import QtQuick
import "pour.js" as P

// The cards that pour out of the bar under its modules (Settings > Bar > Modules: Music, Weather, System, Date). V8.10: each
// has a row of tabs at the top (the open one stretches into a pill with its name) and its pages slide beside each other
// (CardLeaf.qml). V8.40: another module nearby: the card glides there and what is in it slides over; far away: it goes back into
// the bar and pours out over there:
//   music     the player, the whole lyrics, the volume of every app, the visualizer (CardMusic.qml)
//   weather   today, the next days, the sun and the moon (CardWeather.qml)
//   system    now, the last two minutes, what works the most (CardSystem.qml)
//   calendar  the month, the holidays, the year (CardCalendar.qml)
//   sound, bluetooth, wifi, battery, power   what were menus of their own until V8.20 (CardSound.qml ...)
// hug (the Flow bar): the card is one piece with the bar, joined by two soft inward corners; else it floats below it.
// It closes with Esc, a click outside or the same module again.
Item {
    id: pop
    property var pal: null
    property string kind: ""
    property real ax: 0
    property bool down: true
    property real areaW: 1920
    property bool open: false
    property bool hug: false
    property color hugFill: "#141414"
    property var wx: null                       // the weather (the bar fetches it)
    property var st: ({})                       // the numbers (the bar reads them)
    property var sink: null                     // the speakers
    property Item keys: null                    // takes the keyboard back after a text field (Esc closes the card)
    function grab() { if (keys) keys.forceActiveFocus() }
    // the tab every card was left on
    property var tabs: ({})
    function setTab(k, i) { const t = Object.assign({}, tabs); t[k] = i; tabs = t }
    property var memo: ({})                     // what a card asked for the last time, so it is there at once the next time
    readonly property var pages: ({
        music: [["graphic_eq", Tr.t("Player")], ["lyrics", Tr.t("Lyrics")], ["tune", Tr.t("Apps")], ["equalizer", Tr.t("Sound")]],
        system: [["speed", Tr.t("Now")], ["monitoring", Tr.t("Graphs")], ["list", Tr.t("Processes")]],
        calendar: [["calendar_month", Tr.t("Month")], ["celebration", Tr.t("Holidays")], ["calendar_view_month", Tr.t("Year")]],
        weather: [["partly_cloudy_day", Tr.t("Today")], ["date_range", Tr.t("Days")], ["wb_twilight", Tr.t("Sun and moon")]],
        sound: [["volume_up", Tr.t("Volume")], ["speaker", Tr.t("Devices")], ["tune", Tr.t("Apps")]],
        bluetooth: [["bluetooth", Tr.t("My devices")], ["bluetooth_searching", Tr.t("Nearby")]],
        wifi: [["wifi", Tr.t("Networks")], ["monitoring", Tr.t("Details")]],
        battery: [["battery_full", Tr.t("Battery")], ["bolt", Tr.t("Power")], ["mouse", Tr.t("Devices")]],
        power: []
    })
    function cardW(k) { return k === "music" ? 420 : (k === "system" || k === "bluetooth" || k === "wifi" ? 400 : (k === "sound" ? 390 : 372)) }

    // the two that take turns
    property Item leaf: la
    readonly property int glide: Look.ms(420)
    property var later: null                    // [kind, x, fromW]: it folds first and opens there
    function toggle(k, x) {
        if (open && (later ? later[0] : kind) === k) { close(); return }
        if (open && t > 0.25) {
            if (Math.abs(x - ax) > areaW * 0.4) { later = [k, x, fromW]; fold.restart(); return }
            // the next one comes in from the side it is on
            Look.hush(480)
            const dir = x >= ax ? 1 : -1, was = leaf, next = leaf === la ? lb : la
            next.kind = k; next.put(dir)
            leaf = next; kind = k; ax = x
            was.slide(-dir); next.slide(0)
            return
        }
        start(k, x)
    }
    function start(k, x) {
        const other = leaf === la ? lb : la
        other.put(1); other.kind = ""
        leaf.put(0); leaf.kind = k; kind = k
        moving = false; ax = x; moving = true
        if (open) { tAnim.stop(); folding = false; t = 0; tAnim.to = 1; tAnim.duration = Look.ms(480); tAnim.start() } else open = true
    }
    function close() { later = null; fold.stop(); open = false; folding = false }
    SequentialAnimation {
        id: fold
        ScriptAction { script: { tAnim.stop(); pop.t = P.turn(pop.t, false, pop.give); pop.folding = true } }
        NumberAnimation { target: pop; property: "t"; to: 0.02; duration: Look.ms(200) }
        ScriptAction { script: { const l = pop.later; pop.later = null; if (l && pop.open) { pop.fromW = l[2]; pop.start(l[0], l[1]) } } }
    }

    // the module it grows out of: its width on the bar and the bar's height
    property real fromW: 60
    property real barH: 38
    property real t: 0
    onOpenChanged: {
        Look.hush(open ? 560 : 360); tAnim.stop()
        if (t > 0.01) t = P.turn(t, open, give)
        tAnim.to = open ? 1 : 0; tAnim.duration = Math.max(1, open ? Look.ms(480) * (1 - t) : Look.ms(280) * t); tAnim.start()
    }
    NumberAnimation { id: tAnim; target: pop; property: "t"; easing.type: Easing.Linear }
    visible: t > 0.01
    // it pours (pour.js): down out of the module and out to both sides, and it settles with a little give
    readonly property real give: Math.min(1.3, 0.8 * Look.give)
    property bool folding: false
    readonly property bool pours: open && !folding
    readonly property real part: Math.min(0.97, Math.max(fromW / width, 0.38 + 0.62 * Look.broad))
    readonly property real kh: P.high(t, pours, give)
    readonly property real kw: P.wide(t, pours, give, part)          // of its full width
    readonly property real fit: P.fit(kw, kh, Look.broad)
    readonly property real k1: Math.max(0, Math.min(1, t))

    readonly property int pad: 16
    readonly property int tabH: leaf.tabH
    width: cardW(kind)
    Behavior on width { enabled: pop.t > 0.5; NumberAnimation { duration: pop.glide; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
    height: leaf.want
    Behavior on height { enabled: pop.t > 0.5; NumberAnimation { duration: pop.glide; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
    // near a side of the screen a card of the Flow bar goes right to it (a narrow arch was left between its corner and
    // the bar's): that side has no corner of its own, and the screen's rounding goes on under the card
    property bool moving: true
    property real gx: ax                        // where it is on its way to
    Behavior on gx { enabled: pop.moving && pop.t > 0.25; NumberAnimation { duration: pop.glide; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
    function pull(d) { return d < 46 ? 0 : (d < 92 ? (d - 46) * 2 : d) }
    readonly property real wantX: {
        const l = gx - width / 2, r = areaW - width - l
        if (!hug) return Math.max(8, Math.min(areaW - width - 8, l))
        return l <= r ? pull(l) : areaW - width - pull(r)
    }
    x: wantX
    // how close the shape has come to that side while it pours out (0 .. 1)
    readonly property real nearL: hug && t > 0.01 ? Math.max(0, 1 - Math.max(0, x + shape.x) / 24) : 0
    readonly property real nearR: hug && t > 0.01 ? Math.max(0, 1 - Math.max(0, areaW - x - shape.x - shape.width) / 24) : 0
    readonly property color fg: pal ? pal.fg : "#ECEDEE"
    readonly property color dim: pal ? pal.dim : "#A9ADB2"
    readonly property color acc: pal ? pal.primary : "#9ec9bd"
    readonly property color ink: pal ? pal.inkPrimary : "#10201c"
    readonly property color chip: pal ? pal.card : "#2a2c30"
    readonly property color cont: pal ? pal.container : "#333333"
    readonly property color inkCont: pal ? pal.inkContainer : "#ffffff"
    function gb(v) { return v === undefined ? "?" : (v >= 100 ? Math.round(v) : Number(v).toFixed(1)) }

    property real edgeAt: NaN                   // beside a side bar: it grows out of here (within the card)
    readonly property real cx: isNaN(edgeAt) ? gx - x : edgeAt
    readonly property real w: Math.max(20, width * kw)
    readonly property real h: Math.max(0, height * kh)
    Item {
        id: shape
        width: pop.w; height: pop.h
        // under its module at first, and never over the card's own edges
        readonly property real go: Math.max(0, Math.min(1, (pop.kw - pop.part) / (1 - pop.part)))
        x: { const x = pop.cx + (pop.width / 2 - pop.cx) * go - width / 2; return width > pop.width ? (pop.width - width) / 2 : Math.max(0, Math.min(pop.width - width, x)) }
        y: pop.down ? 0 : pop.height - height
        opacity: pop.hug ? 1 : Math.min(1, pop.t * 5)
        Shadow { anchors.fill: bg; radius: bg.radius; on: !pop.hug && Look.shadows && Look.shadowPanels; size: Look.shadowSize * 0.8; strength: Look.shadowStrength * pop.k1 }
        Rectangle {
            id: bg
            anchors.fill: parent
            readonly property real r: Look.sq ? 0 : Math.min(height / 2, width / 2, 28)
            radius: r
            topLeftRadius: pop.hug && pop.down ? 0 : r * (1 - pop.nearL); topRightRadius: pop.hug && pop.down ? 0 : r * (1 - pop.nearR)
            bottomLeftRadius: pop.hug && !pop.down ? 0 : r * (1 - pop.nearL); bottomRightRadius: pop.hug && !pop.down ? 0 : r * (1 - pop.nearR)
            color: pop.hug ? pop.hugFill : (pop.pal ? pop.pal.surface : "#141414")
            border.width: pop.hug ? 0 : 1; border.color: pop.pal ? pop.pal.line : Qt.rgba(1, 1, 1, 0.06)
            Frame { visible: Look.sq && Look.frameIn > 0 }
        }
        readonly property real er: pop.hug ? Math.min(22, pop.h * 0.5) : 0
        Ear { r: pop.nearL * 20; fill: pop.hugFill; turn: pop.down ? 0 : 3; x: -Math.min(0, shape.x); y: pop.down ? shape.height : -r }
        Ear { r: pop.nearR * 20; fill: pop.hugFill; turn: pop.down ? 1 : 2; x: shape.width - r - Math.max(0, shape.x + shape.width - pop.width); y: pop.down ? shape.height : -r }
        Ear { visible: pop.hug && !Look.sq && pop.nearL < 0.01; r: shape.er; fill: pop.hugFill; turn: pop.down ? 1 : 2; x: -r; y: pop.down ? 0 : shape.height - r }
        Ear { visible: pop.hug && !Look.sq && pop.nearR < 0.01; r: shape.er; fill: pop.hugFill; turn: pop.down ? 0 : 3; x: shape.width; y: pop.down ? 0 : shape.height - r }
        MouseArea { anchors.fill: parent }        // clicks inside do not fall through to the desktop
        Item {
            anchors.fill: parent
            clip: true
            // the content is as big as the shape has room for, so nothing of it is ever cut off
            Item {
                id: content
                x: (shape.width - width) / 2; y: pop.down ? 0 : shape.height - height
                width: pop.width; height: pop.height
                opacity: P.seen(pop.kw, pop.kh, pop.pours, Look.broad); scale: pop.fit
                transformOrigin: pop.down ? Item.Top : Item.Bottom
                CardLeaf { id: la; pop: pop }
                CardLeaf { id: lb; pop: pop; off: 1 }
            }
        }
    }
}
