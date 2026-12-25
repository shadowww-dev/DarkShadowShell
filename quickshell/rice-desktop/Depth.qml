pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// V8.10: what stands in front on your wallpaper (rice-depth cuts it out, ~/.cache/rice/depth.json): the lock screen's
// clock and the desktop clock can go behind it. ok is false when the wallpaper has nothing like that.
Singleton {
    id: dp
    readonly property string home: Quickshell.env("HOME")
    property string wall: ""                 // the wallpaper the cutout belongs to
    property string cut: ""
    property bool ok: false
    property string why: ""                  // setup | nothing | video | none
    property real ratio: 16 / 9              // of the picture
    property var grid: []                    // 27 rows of 48 digits: how much of the subject is there (0-9)
    // the wallpaper now
    property string current: ""
    readonly property bool on: ok && cut !== "" && wall === current
    function read(t) {
        let j = {}
        try { j = JSON.parse(t) } catch (e) { return }
        wall = j.wall || ""; grid = j.grid || []; why = j.why || ""
        ratio = j.w > 0 && j.h > 0 ? j.w / j.h : 16 / 9
        cut = j.cut || ""; ok = j.ok === true
    }
    FileView { path: dp.home + "/.cache/rice/depth.json"; watchChanges: true; printErrors: false; onFileChanged: reload(); onLoaded: dp.read(text()) }
    FileView { path: dp.home + "/.cache/hyprquickpaper-current"; watchChanges: true; printErrors: false
        onFileChanged: reload(); onLoaded: dp.current = text().trim() }

    // how much of the box (x, y, w, h: parts of the screen, 0..1) the subject covers, on a screen sw x sh (the
    // wallpaper fills it, so a part of the picture is cut off at two sides)
    function covered(x, y, w, h, sw, sh) {
        if (!on || grid.length < 27) return 0
        const s = sw / sh, fx = s < ratio ? s / ratio : 1, fy = s > ratio ? ratio / s : 1
        const gx = function(v) { return ((v - 0.5) * fx + 0.5) * 48 }, gy = function(v) { return ((v - 0.5) * fy + 0.5) * 27 }
        const x0 = Math.max(0, Math.min(47, Math.floor(gx(x)))), x1 = Math.max(x0, Math.min(47, Math.ceil(gx(x + w)) - 1))
        const y0 = Math.max(0, Math.min(26, Math.floor(gy(y)))), y1 = Math.max(y0, Math.min(26, Math.ceil(gy(y + h)) - 1))
        let a = 0, n = 0
        for (let j = y0; j <= y1; j++) for (let i = x0; i <= x1; i++) { a += Number(grid[j].charAt(i)); n++ }
        return n > 0 ? a / (9 * n) : 0
    }
    // a good place for a clock w x h (parts of the screen): the subject may cross it, but every digit can still be
    // read. digits: their boxes inside the clock, each { x, y, w, h } as parts of it. Returns its centre and f, how much
    // smaller it has to be for that
    function place(w0, h0, digits, sw, sh) {
        if (!on || !(w0 > 0) || !(h0 > 0)) return { x: 0.5, y: 0.32, f: 1 }
        let best = null
        for (const f of [1, 0.88, 0.76, 0.66, 0.56]) {
            const w = w0 * f, h = h0 * f
            if (w > 0.94) continue
            for (let cy = 0.085 + h / 2; cy <= 0.6; cy += 0.025)
                for (let cx = w / 2 + 0.03; cx <= 1 - w / 2 - 0.029; cx += 0.02) {
                    const x = cx - w / 2, y = cy - h / 2
                    let worst = 0, all = 0
                    for (const d of digits) { const c = covered(x + d.x * w, y + d.y * h, d.w * w, d.h * h, sw, sh); worst = Math.max(worst, c); all += c / digits.length }
                    let s = -Math.abs(cx - 0.5) * 0.5 - Math.abs(cy - 0.3) * 0.7 - (1 - f) * 1.3
                    s -= Math.max(0, worst - 0.3) * 5
                    s += Math.min(all, 0.14) * 2.4                  // a little of it in front is what makes the depth
                    if (best === null || s > best.s) best = { x: cx, y: cy, f: f, s: s }
                }
        }
        return best || { x: 0.5, y: 0.32, f: 1 }
    }
}
