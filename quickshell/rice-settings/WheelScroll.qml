import QtQuick

// Scrolling a page with the mouse wheel or the touchpad. Put it inside the Flickable:
//   WheelScroll { id: wsc; flick: flick }                 (sideways: horizontal: true)
// and keep the page's own Behavior on contentY for jumps (search) with  enabled: ... && !wsc.active
// The mouse wheel glides to where the notches point; the touchpad moves the page with your fingers, as they go.
// (Before, each wheel step started from where the last glide had got to so far: quick touchpad events added up to
// less than they should, and the page jumped back a little.)
WheelHandler {
    id: ws
    property Flickable flick: null
    property bool horizontal: false
    property real k: Prefs.wheel
    // it moves, or was scrolled a moment ago: the page's Behavior stays out of the way. V8.30: until the glide has really
    // ended. It used to say so 220 ms after the notch while the view still ran: the Behavior then caught every frame of it,
    // the page stopped short and the animation ran on for ever
    readonly property bool active: glide.running || rest.running || lift.running
    property var outer: null                      // a box inside a page: the page's WheelScroll, which scrolls on
                                                  // when the box is at its top or bottom
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    readonly property string prop: horizontal ? "contentX" : "contentY"
    function limit(v) {
        const max = horizontal ? Math.max(0, flick.contentWidth - flick.width) : Math.max(0, flick.contentHeight - flick.height)
        return Math.max(0, Math.min(max, v))
    }
    // ---------- the motion ----------
    // V8.30: a spring that is exactly damped: it speeds up softly, runs, and lands softly. (It used to jump off at full
    // speed on the first frame, which on a mouse wheel looked like a step and not like a glide.) Notches in a row only
    // move the goal, the speed stays.
    property real goal: 0
    property real speed: 0                        // pixels a second
    property real spring: 0.13                    // about how long it takes, in seconds
    readonly property bool gliding: glide.running
    property FrameAnimation glide: FrameAnimation {
        onTriggered: {
            const f = ws.flick
            if (!f || f.dragging) { ws.halt(); return }
            const dt = Math.max(0.001, Math.min(0.04, frameTime)), cur = f[ws.prop], aim = ws.limit(ws.goal)
            const w = 2 / ws.spring, x = w * dt, k = 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x)
            const off = cur - aim, tmp = (ws.speed + w * off) * dt
            ws.speed = (ws.speed - w * tmp) * k
            const next = aim + (off + tmp) * k
            if (Math.abs(aim - next) < 0.35 && Math.abs(ws.speed) < 12) { f[ws.prop] = aim; ws.halt() }
            else f[ws.prop] = next
        }
    }
    function halt() { glide.stop(); speed = 0 }
    function run(v, s) { goal = limit(v); spring = s; if (!glide.running) glide.start() }

    // ---------- a wheel or fingers? ----------
    // Fingers give pixels, and an angle that is exactly 12 times as big. A wheel gives notches (120 each); some mice and
    // compositors send pixels with them, or only pixels in one big step: that is still a wheel, and glides
    function fingers(e) {
        const side = horizontal && (e.angleDelta.x !== 0 || e.pixelDelta.x !== 0)
        const px = side ? e.pixelDelta.x : e.pixelDelta.y, a = side ? e.angleDelta.x : e.angleDelta.y
        if (px === 0 || Math.abs(a - 12 * px) > 12) return false
        return Date.now() - lastT < 160 || Math.abs(px) < 10
    }
    // fingers: the view goes with them, and runs on a little when you let go
    property real lastT: 0
    property real throwV: 0
    property Timer lift: Timer { interval: 45; onTriggered: { if (Math.abs(ws.throwV) > 260 && ws.flick && !ws.glide.running) { ws.speed = ws.throwV; ws.run(ws.flick[ws.prop] + ws.throwV * 0.2, 0.34) } ws.throwV = 0 } }
    function drag(px) {
        const now = Date.now(), dt = Math.max(4, Math.min(60, now - lastT)) / 1000
        lastT = now
        halt()
        throwV = throwV * 0.6 + px / dt * 0.4
        flick[prop] = limit(flick[prop] + px)
        lift.restart()
    }
    property Timer rest: Timer { interval: 220 }
    onWheel: function(e) { take(e) }
    function take(e) {
        if (!flick) return
        const cur = flick[prop], touch = fingers(e)
        const p = touch ? e.pixelDelta : e.angleDelta
        const d = horizontal ? (p.x !== 0 ? p.x : p.y) : p.y
        if (d === 0) return
        const to = limit((glide.running ? goal : cur) - (touch ? d * 1.3 * Math.max(0.4, Prefs.scroll) : d * (horizontal ? 1.15 : k)))
        // a box inside a page at its end: the page scrolls instead
        if (outer && Math.abs(to - cur) < 0.5 && !glide.running) { outer.take(e); return }
        rest.restart()
        if (touch) drag(-d * 1.3 * Math.max(0.4, Prefs.scroll)); else run(to, 0.13)
    }
}
