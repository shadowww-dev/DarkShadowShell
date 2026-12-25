import QtQuick

// Smooth scrolling, the same everywhere. Put it inside a Flickable, ListView or GridView:
//   SmoothWheel { flick: list }                 (sideways: horizontal: true)
// The mouse wheel only moves the goal and the view glides there; a touchpad moves the view with your fingers.
WheelHandler {
    id: ws
    property Flickable flick: null
    property bool horizontal: false
    property real step: 140                       // pixels a notch
    signal used()                                 // the user scrolled (a view that follows something lets go for a while)
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    acceptedModifiers: Qt.NoModifier              // Ctrl + wheel stays free for zooming
    enabled: !!flick && (horizontal ? flick.contentWidth > flick.width + 1 : flick.contentHeight > flick.height + 1)
    readonly property string prop: horizontal ? "contentX" : "contentY"
    function limit(v) {
        const f = flick
        const lo = horizontal ? f.originX - f.leftMargin : f.originY - f.topMargin
        const hi = horizontal ? f.originX + f.contentWidth - f.width + f.rightMargin : f.originY + f.contentHeight - f.height + f.bottomMargin
        return Math.max(lo, Math.min(Math.max(lo, hi), v))
    }
    // go somewhere softly (a list that brings the chosen row into view)
    function to(v) { run(v, 0.13) }
    function stop() { halt() }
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
    onWheel: function(e) {
        if (!flick) return
        const f = fingers(e), p = f ? e.pixelDelta : e.angleDelta
        const d = horizontal ? (p.x || p.y) : p.y
        if (d === 0) return
        used()
        if (f) { drag(-d * 1.4); return }
        run((glide.running ? goal : flick[prop]) - d / 120 * step, 0.13)
    }
}
