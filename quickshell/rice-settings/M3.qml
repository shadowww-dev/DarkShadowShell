pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The colors of Settings, in the spirit of Material 3: tonal surfaces and one key color taken from your theme
// (the accent of Theme / your wallpaper). Every part of Settings reads them from here.
Singleton {
    id: m
    property string seed: "#9ec9bd"
    // V4.98 Minimal mode (Settings > Look & Feel; rice-minimal): every corner square
    property bool sq: false
    property string frame: "double"
    property bool minSolid: false      // Minimal mode with Solid windows: no blur, no transparency
    FileView {
        path: Quickshell.env("HOME") + "/.config/rice/minimal.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { const j = JSON.parse(text()); m.sq = j.on === true; m.frame = j.frame || "double"; m.minSolid = j.on === true && j.solid === true && (j.v || 1) >= 2 } catch (e) { m.sq = false } }
        onLoadFailed: m.sq = false
    }
    // the accent of your theme (matugen writes it with every new wallpaper): read again whenever it changes, so
    // Settings takes the new colors while it is open (it kept the old ones, e.g. green on a black wallpaper)
    FileView {
        path: Quickshell.env("HOME") + "/.config/rice/colors.css"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const r = /@define-color accent *(#[0-9a-fA-F]{6})/.exec(text())
            if (r) m.seed = r[1]
        }
    }

    function rgb(c) { const q = Qt.color(c); return [q.r, q.g, q.b] }
    function mix(a, b, k) { const x = rgb(a), y = rgb(b); return Qt.rgba(x[0] + (y[0] - x[0]) * k, x[1] + (y[1] - x[1]) * k, x[2] + (y[2] - x[2]) * k, 1) }
    function lum(c) { const x = rgb(c); return 0.299 * x[0] + 0.587 * x[1] + 0.114 * x[2] }
    function alpha(c, a) { const x = rgb(c); return Qt.rgba(x[0], x[1], x[2], a) }
    // the key color, light enough to read on the dark surfaces
    function lift(c, target) { let k = 0; while (k < 0.9 && lum(mix(c, "#ffffff", k)) < target) k += 0.05; return mix(c, "#ffffff", k) }

    // V9.1.2: real color instead of grey with a hint of it: every surface takes the hue of your theme, each step a little lighter
    // and fuller. A grey theme (a black and white wallpaper) stays grey, its groups keep their own soft color
    readonly property color sc: Qt.color(seed)
    readonly property bool mono: sc.hslHue < 0 || sc.hslSaturation < 0.08
    readonly property real hue: mono ? 0.6 : sc.hslHue
    readonly property real sat: mono ? 0.16 : Math.max(0.34, Math.min(0.72, sc.hslSaturation * 1.1))
    function hsl(h, s, l) { return Qt.hsla(((h % 1) + 1) % 1, Math.max(0, Math.min(1, s)), l, 1) }
    readonly property color primary: hsl(hue, mono ? 0.22 : Math.max(0.55, sat), 0.77)
    readonly property color inkPrimary: hsl(hue, sat * 0.8, 0.12)
    readonly property color primaryContainer: hsl(hue, sat * 0.8, 0.27)
    readonly property color inkPrimaryC: hsl(hue, sat, 0.9)
    readonly property color secondaryContainer: hsl(hue, sat * 0.62, 0.235)
    readonly property color inkSecondaryC: hsl(hue, sat * 0.9, 0.91)
    readonly property color tertiary: hsl(hue + 0.15, mono ? 0.3 : 0.58, 0.77)

    readonly property color surface: hsl(hue, sat * 0.5, 0.062)
    readonly property color surfaceLow: hsl(hue, sat * 0.44, 0.092)
    readonly property color surfaceC: hsl(hue, sat * 0.44, 0.132)
    readonly property color surfaceHigh: hsl(hue, sat * 0.42, 0.172)
    readonly property color surfaceHighest: hsl(hue, sat * 0.4, 0.22)
    readonly property color ink: hsl(hue, sat * 0.4, 0.93)
    readonly property color inkDim: hsl(hue, sat * 0.24, 0.74)
    readonly property color outline: hsl(hue, sat * 0.18, 0.57)
    readonly property color outlineVariant: hsl(hue, sat * 0.34, 0.27)
    readonly property color error: "#FFB4AB"
    // more roles for tonal surfaces
    readonly property color secondary: hsl(hue, sat * 0.45, 0.76)
    readonly property color tertiaryContainer: hsl(hue + 0.15, mono ? 0.14 : 0.4, 0.26)
    readonly property color inkTertiaryC: hsl(hue + 0.15, mono ? 0.3 : 0.6, 0.9)
    readonly property color errorContainer: "#93000A"
    readonly property color inkErrorC: "#FFDAD6"
    readonly property color surfaceLowest: hsl(hue, sat * 0.5, 0.045)
    readonly property color surfaceBright: hsl(hue, sat * 0.38, 0.265)
    readonly property color inverseSurface: hsl(hue, sat * 0.3, 0.9)
    readonly property color inversePrimary: hsl(hue, sat, 0.36)
    // the little stage behind live previews
    readonly property color stageTop: mix(surfaceHigh, primary, 0.14)
    readonly property color stageBottom: surfaceLow

    // every group of Settings has a color of its own, pulled a little towards the one of your theme so they belong together.
    // group: the one that is open (shell.qml); tone: its colors, for the badge of a section, the open tab, the sign in the header
    property int group: 0
    readonly property var hues: [hue, 0.93, 0.76, 0.5, 0.61, 0.45, 0.07, 0.31, 0.985, 0.13, 0.39]
    readonly property var tones: hues.map(function(h) {
        let d = m.hue - h; d -= Math.round(d)
        const x = m.mono ? h : h + d * 0.16, s = m.mono ? 0.42 : 0.6
        return { c: m.hsl(x, s, 0.76), ink: m.hsl(x, s * 0.8, 0.13), box: m.hsl(x, s * 0.62, 0.225), inkBox: m.hsl(x, s, 0.86) }
    })
    readonly property var tone: tones[Math.max(0, Math.min(tones.length - 1, group))]

    // shape: corner sizes
    readonly property real shapeK: Prefs.cornerScale
    readonly property int rS: Math.round(10 * shapeK)
    readonly property int rM: Math.round(16 * shapeK)
    readonly property int rL: Math.round(24 * shapeK)
    readonly property int rXL: Math.round(30 * shapeK)
    // Rows next to each other join into one group (Material 3 Expressive, like the settings of Android 16):
    // true when the nearest shown item before (d = -1) or after (d = 1) the host in its Column is a row too.
    // Repeaters and empty spacers are skipped; anything else (a title, a card) ends the group.
    function near(h, d) {
        if (!h || !h.parent) return false
        const p = h.parent
        if (p.spacing === undefined || p.layoutDirection !== undefined) return false
        const c = p.children
        let i = -1
        for (let k = 0; k < c.length; k++) if (c[k] === h) { i = k; break }
        if (i < 0) return false
        for (let k = i + d; k >= 0 && k < c.length; k += d) {
            const s = c[k]
            if (!s || !s.visible) continue
            if (s.joinable === true) return true
            if (s.width === 0 || s.height === 0) continue
            return false
        }
        return false
    }
    // the corners of a grouped row: round at the ends of a group, small inside it
    readonly property int rRowOut: Math.round(22 * shapeK)
    readonly property int rRowIn: Math.round(6 * shapeK)
    readonly property int rowGap: 3
    // motion: Material's emphasized curve, or a small spring (Settings > Motion)
    readonly property var emph: [0.2, 0, 0, 1, 1, 1]
    readonly property bool bouncy: Prefs.motion === "expressive"
    function d(ms) { return Math.round(ms / Prefs.motionSpeed) }
    readonly property int springy: bouncy ? Easing.OutBack : Easing.OutCubic
}
