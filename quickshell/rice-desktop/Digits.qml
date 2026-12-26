import QtQuick
import QtQuick.Shapes

// V8.10: a clock whose digits are drawn, not typed. Every digit is one stroke of a pen inside a box of any size, so
// it can be as tall as you like and the line keeps its width and its round corners. When a minute passes the line
// flows from one digit into the next, and `draw` (0..1) lets the pen write them.
//   look: line (one round line), bubble (thick), fine (a hair), rail (a line inside a line), beads (pearls)
// The same file draws the desktop clock, the lock screen's and the pictures in Edit mode.
Item {
    id: dg
    property string text: "1022"              // hours, then minutes; a one-digit hour is fine
    property string look: "line"
    property bool stack: false                // the hours over the minutes
    property real size: 200                   // the height of a digit
    property real tall: 1.9                   // height : width
    property color colA: "#8fd0cf"            // the hours
    property color colB: "#ffffff"            // the minutes
    property real draw: 1                     // the pen: 0 nothing yet, 1 all of it
    property int points: 52                   // of each line
    property real inset: 0                    // the line this much thinner on each side, in the same place (the rim of the Glass clock)
    property bool live: true                  // off in small pictures: no flow

    readonly property real wide: look === "bubble" ? 1.12 : 1
    readonly property real dw: Math.round(size / tall * wide)
    readonly property real pen: {
        const u = size / tall
        return Math.max(1.5, look === "bubble" ? u * 0.4 : look === "fine" ? u * 0.045 : look === "rail" ? u * 0.25 : look === "beads" ? u * 0.13 : u * 0.17)
    }
    readonly property real gap: Math.round(dw * (look === "bubble" ? 0.14 : 0.24))
    readonly property real mid: Math.round(dw * (look === "bubble" ? 0.42 : 0.62))
    readonly property int hn: Math.max(1, text.length - 2)
    readonly property real rowH: size
    readonly property real leading: Math.round(size * (look === "bubble" ? 0.05 : 0.13))
    function rowW(n) { return n * dw + (n - 1) * gap }
    implicitWidth: stack ? rowW(2) : rowW(hn) + mid + rowW(2)
    implicitHeight: stack ? size * 2 + leading : size
    width: implicitWidth; height: implicitHeight

    // where each digit is, as parts of the whole clock (Depth.qml looks for a place where all of them can be read)
    readonly property var boxes: {
        const o = []
        const W = Math.max(1, implicitWidth), H = Math.max(1, implicitHeight)
        for (let i = 0; i < hn; i++) o.push({ x: (stack && hn === 1 ? (W - dw) / 2 : i * (dw + gap)) / W, y: 0, w: dw / W, h: size / H })
        for (let i = 0; i < 2; i++) o.push({ x: ((stack ? 0 : rowW(hn) + mid) + i * (dw + gap)) / W, y: stack ? (size + leading) / H : 0, w: dw / W, h: size / H })
        return o
    }

    // ---------- the pen ----------
    // points [x, y] on the way through the digit c in a box w x h (rx, ry: the round corners)
    function strokes(c, w, h) {
        const P = []
        const rx = w / 2, r = Math.min(rx, h / 2), r2 = Math.min(rx, h / 4)      // full height / half height corners
        const m = h / 2
        function to(x, y) { P.push([x, y]) }
        // a quarter (or any part) of an ellipse, angles in degrees, 0 = right, 90 = down
        function arc(cx, cy, ax, ay, a0, a1) {
            const n = Math.max(4, Math.round(Math.abs(a1 - a0) / 7.5))
            for (let i = 0; i <= n; i++) { const a = (a0 + (a1 - a0) * i / n) * Math.PI / 180; P.push([cx + ax * Math.cos(a), cy + ay * Math.sin(a)]) }
        }
        function bez(x0, y0, x1, y1, x2, y2, x3, y3) {
            for (let i = 0; i <= 18; i++) { const t = i / 18, u = 1 - t
                P.push([u * u * u * x0 + 3 * u * u * t * x1 + 3 * u * t * t * x2 + t * t * t * x3,
                        u * u * u * y0 + 3 * u * u * t * y1 + 3 * u * t * t * y2 + t * t * t * y3]) }
        }
        switch (c) {
        case "0": arc(rx, r, rx, r, -90, -270 + 90); arc(rx, h - r, rx, r, 180, 0); arc(rx, r, rx, r, 0, -90); break
        case "1": bez(w * 0.12, h * 0.17, w * 0.36, h * 0.15, w * 0.58, h * 0.09, w * 0.62, 0); to(w * 0.62, h); break
        case "2": arc(rx, r2, rx, r2, 180, 360); to(w, h * 0.34)
                  bez(w, h * 0.34, w, h * 0.62, 0, h * 0.62, 0, h * 0.9); to(0, h); to(w, h); break
        case "3": arc(rx, r2, rx, r2, 180, 360); to(w, m - r2); arc(rx, m - r2, rx, r2, 0, 90); to(w * 0.38, m)
                  to(rx, m); arc(rx, m + r2, rx, r2, -90, 0); to(w, h - r2); arc(rx, h - r2, rx, r2, 0, 180); break
        case "4": to(w * 0.76, h); to(w * 0.76, 0); to(0, h * 0.7); to(w, h * 0.7); break
        case "5": to(w * 0.94, 0); to(0, 0); to(0, h * 0.42); to(rx, h * 0.42); arc(rx, h * 0.42 + r2, rx, r2, -90, 0)
                  to(w, h - r2); arc(rx, h - r2, rx, r2, 0, 180); break
        case "6": arc(rx, r2, rx, r2, -10, -180); to(0, h - r2); arc(rx, h - r2, rx, r2, 180, 0); to(w, h * 0.44 + r2)
                  arc(rx, h * 0.44 + r2, rx, r2, 0, -180); break
        case "7": to(0, 0); to(w, 0); bez(w, 0, w, h * 0.3, w * 0.36, h * 0.52, w * 0.34, h); break
        case "8": { const q = w * 0.06
                  arc(rx, m - r2, rx - q, r2, 90, 180); to(q, r2); arc(rx, r2, rx - q, r2, 180, 360); to(w - q, m - r2); arc(rx, m - r2, rx - q, r2, 0, 90)
                  arc(rx, m + r2, rx, r2, -90, -180); to(0, h - r2); arc(rx, h - r2, rx, r2, 180, 0); to(w, m + r2); arc(rx, m + r2, rx, r2, 0, -90); break }
        case "9": return strokes("6", w, h).map(function(p) { return [w - p[0], h - p[1]] })
        }
        return P
    }
    // the same way in n points with the same distance between them. Sharp corners keep a point of their own
    function even(P, n) {
        if (P.length === 0) return []
        const L = [0]
        for (let i = 1; i < P.length; i++) L.push(L[i - 1] + Math.hypot(P[i][0] - P[i - 1][0], P[i][1] - P[i - 1][1]))
        const all = L[L.length - 1], out = []
        let j = 1
        for (let k = 0; k < n; k++) {
            const d = all * k / (n - 1)
            while (j < P.length - 1 && L[j] < d) j++
            const s = L[j] - L[j - 1], t = s > 0 ? (d - L[j - 1]) / s : 0
            out.push([P[j - 1][0] + (P[j][0] - P[j - 1][0]) * t, P[j - 1][1] + (P[j][1] - P[j - 1][1]) * t])
        }
        // corners: the nearest point moves onto it
        for (let i = 1; i < P.length - 1; i++) {
            const ax = P[i][0] - P[i - 1][0], ay = P[i][1] - P[i - 1][1], bx = P[i + 1][0] - P[i][0], by = P[i + 1][1] - P[i][1]
            const la = Math.hypot(ax, ay), lb = Math.hypot(bx, by)
            if (la < 1e-6 || lb < 1e-6) continue
            if ((ax * bx + ay * by) / (la * lb) < 0.75) out[Math.round(L[i] / all * (n - 1))] = [P[i][0], P[i][1]]
        }
        return out
    }

    component Digit: Item {
        id: one
        property string ch: "0"
        property color color: "white"
        property int nth: 0
        width: dg.dw; height: dg.size
        readonly property real bw: Math.max(1, width - dg.pen)
        readonly property real bh: Math.max(1, height - dg.pen)
        property var from: []
        property var goal: []
        property real flow: 1
        NumberAnimation { id: flowA; target: one; property: "flow"; from: 0; to: 1; duration: 900; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.3, 0, 0.1, 1, 1, 1] }
        // the points as they are now (worked out in step(), not in a binding: they change with every frame of a flow)
        property var now: []
        property var line: []
        function step() {
            const a = from, b = goal, t = flow
            let l = b
            if (t < 1 && a.length === b.length) {
                l = []
                for (let i = 0; i < b.length; i++) l.push([a[i][0] + (b[i][0] - a[i][0]) * t, a[i][1] + (b[i][1] - a[i][1]) * t])
            }
            now = l
            trim()
        }
        function trim() {
            const l = now, n = l.length, o = []
            if (n < 2 || pen <= 0.001) { line = []; return }
            const q = pen * (n - 1), k = Math.floor(q), f = q - k
            for (let i = 0; i <= Math.min(k, n - 1); i++) o.push(Qt.point(l[i][0], l[i][1]))
            if (f > 0.01 && k < n - 1) o.push(Qt.point(l[k][0] + (l[k + 1][0] - l[k][0]) * f, l[k][1] + (l[k + 1][1] - l[k][1]) * f))
            line = o
        }
        onFlowChanged: step()
        onPenChanged: trim()
        function make(anim) {
            const n = dg.even(dg.strokes(ch, bw, bh), dg.points)
            if (anim && dg.live && goal.length === n.length) { const f = now; flowA.stop(); from = f; goal = n; flow = 0; flowA.start() }
            else { flowA.stop(); goal = n; from = []; flow = 1 }
            step()
        }
        onChChanged: make(true)
        onBwChanged: make(false)
        onBhChanged: make(false)
        Component.onCompleted: make(false)
        // the pen writes the digits one a little after the other
        readonly property real pen: Math.max(0, Math.min(1, dg.draw * (1 + 3 * 0.22) - nth * 0.22))
        Shape {
            visible: dg.look !== "beads" && one.pen > 0.001
            x: dg.pen / 2; y: dg.pen / 2
            width: one.bw; height: one.bh
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: one.color
                strokeWidth: Math.max(0.5, dg.pen - 2 * dg.inset); fillColor: "transparent"
                capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                PathPolyline { path: one.line }
            }
            ShapePath {
                // (solid: a see-through line shows where it crosses itself)
                strokeColor: dg.look === "rail" ? Qt.hsla(Math.max(0, one.color.hslHue), one.color.hslSaturation * 0.7, one.color.hslLightness * 0.32, 1) : "transparent"
                strokeWidth: dg.look === "rail" ? Math.max(1.5, dg.pen * 0.24) : -1; fillColor: "transparent"
                capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                PathPolyline { path: dg.look === "rail" ? one.line : [] }
            }
        }
        // pearls: they roll to their new places when the digit changes
        readonly property int pearlN: dg.look !== "beads" ? 0 : Math.max(8, Math.round((bw + bh) * 1.9 / (dg.pen * 1.5)))
        readonly property var pearls: pearlN > 0 ? dg.even(now, pearlN) : []
        Repeater {
            model: one.pearlN
            delegate: Rectangle {
                required property int index
                readonly property var p: one.pearls[index] || [0, 0]
                readonly property real on: Math.max(0, Math.min(1, one.pen * (one.pearlN + 4) - index))
                width: dg.pen; height: width; radius: width / 2
                x: p[0]; y: p[1]
                color: one.color; scale: on; opacity: on; visible: on > 0
                antialiasing: true
            }
        }
    }
    Repeater {
        model: 4
        delegate: Digit {
            required property int index
            readonly property bool hour: index < 2
            readonly property int i: hour ? index - (2 - dg.hn) : dg.hn + index - 2      // where it is in the text
            visible: i >= 0
            ch: i >= 0 && i < dg.text.length ? dg.text.charAt(i) : "0"
            nth: index
            color: hour ? dg.colA : dg.colB
            x: dg.stack ? (hour ? (dg.hn === 1 ? (dg.width - dg.dw) / 2 : index * (dg.dw + dg.gap)) : (index - 2) * (dg.dw + dg.gap))
                        : (hour ? i * (dg.dw + dg.gap) : dg.rowW(dg.hn) + dg.mid + (index - 2) * (dg.dw + dg.gap))
            y: dg.stack && !hour ? dg.size + dg.leading : 0
        }
    }
}
