import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

ShellRoot {
FloatingWindow {
    id: win
    // never translated: Hyprland and niri find the window by this title (its blur, size and floating rules)
    title: "Rice Settings"
    // about half of a 1080p screen, a little bigger on bigger screens, never more than fits
    readonly property var scr0: Quickshell.screens && Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    readonly property int sw0: scr0 ? scr0.width : 1920
    readonly property int sh0: scr0 ? scr0.height : 1080
    implicitWidth: Prefs.winW(sw0, Prefs.size)
    implicitHeight: Prefs.winH(sh0, Prefs.size)
    // While the size changes the window is pinned to it for a moment (Hyprland keeps a floating window inside these limits)
    property bool pin: false
    minimumSize: pin ? Qt.size(implicitWidth, implicitHeight) : Qt.size(0, 0)
    maximumSize: pin ? Qt.size(implicitWidth, implicitHeight) : Qt.size(16384, 16384)
    // A floating window cannot resize itself on Wayland, only Hyprland can. rice-settings-size asks it and checks the result.
    property bool sizeAgain: false
    function applySize() {
        pin = true
        unpin.restart()
        if (sizer.running) sizeAgain = true; else sizer.running = true
    }
    Process {
        id: sizer
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-settings-size\" \"$1\" \"$2\" >/dev/null 2>&1 || true", "_", String(win.implicitWidth), String(win.implicitHeight)]
        onExited: if (win.sizeAgain) { win.sizeAgain = false; running = true }
    }
    Timer { id: unpin; interval: 1200; onTriggered: win.pin = false }
    Timer { interval: 600; running: true; onTriggered: win.applySize() }
    Timer { id: sizeSoon; interval: 120; onTriggered: win.applySize() }
    Connections { target: Prefs; function onSizeChanged() { sizeSoon.restart() } }
    color: "transparent"
    // RICE_SETTINGS_HIDDEN=1 (rice-settings preload, at login): it starts hidden and waits, so the first opening is
    // instant too
    readonly property bool startHidden: Quickshell.env("RICE_SETTINGS_HIDDEN") === "1"
    visible: !startHidden
    // Closed, Settings waits hidden (rice-settings wakes it through ~/.cache/rice/settings-show), so opening it again
    // is instant. It stays ready; only without blur (gaming mode) it quits after three minutes, to free the memory.
    // ~/.cache/rice/settings-parked: it is waiting.
    property bool parked: false
    function park() {
        parked = true
        if (flat) parkT.restart()
        else lazyP.running = true
        Quickshell.execDetached(["bash", "-c", "mkdir -p \"$HOME/.cache/rice\"; : > \"$HOME/.cache/rice/settings-parked\""])
    }
    // closed for a while after a walk through many pages: a new, fresh one takes its place and waits (what the pages
    // had loaded is not all given back by a running program). Not while a page still works on something
    property var been: ({})
    readonly property bool told: { Prefs.win = win; return true }
    Timer {
        id: freshT; interval: 120000
        onTriggered: {
            if (win.visible || Object.keys(win.been).length < 4) return
            const l = pagesHolder.children
            for (let i = 0; i < l.length; i++) if (l[i].working && l[i].working()) { freshT.restart(); return }
            Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-settings\" park; sleep 0.5; exec \"$HOME/.local/bin/rice-settings\" preload"])
        }
    }
    onVisibleChanged: {
        Prefs.shown = visible
        if (visible) freshT.stop(); else freshT.restart()
        if (!visible) park()
        else if (parked) {
            parked = false; parkT.stop()
            Quickshell.execDetached(["bash", "-c", "rm -f \"$HOME/.cache/rice/settings-parked\""])
            sizeSoon.restart()
            // it may have waited a long time: what the pages show is read again
            hrefresh.restart()
        }
    }
    // "Keep Settings ready" turned off (rice-settings lazy): it quits after a minute
    Process { id: lazyP; command: ["bash", "-c", "[ ! -e \"$HOME/.config/rice/settings-keep\" ]"]
        onExited: function(code) { if (code === 0 && win.parked) parkT.restart() } }
    Timer { id: parkT; interval: 60000; onTriggered: { Quickshell.execDetached(["bash", "-c", "rm -f \"$HOME/.cache/rice/settings-parked\""]); Qt.quit() } }
    // "TIME PAGE" opens it (on that page; "-" keeps the page), "TIME hide" closes it
    property string lastShow: ""
    property bool showPrimed: false
    function showReq(t) {
        t = (t || "").trim()
        if (!showPrimed) { showPrimed = true; lastShow = t; return }
        if (t === "" || t === lastShow) return
        lastShow = t
        const w = t.split(/\s+/)
        if (w[1] === "hide") { visible = false; return }
        let n = parseInt(w[1])
        if (n === 3 || n === 45) n = 2          // Bar layout and Bar styles are on the Bar page now
        if (!isNaN(n) && n >= 0 && n < pages.length && pages[n].name !== "") page = n
        visible = true
    }
    // which Settings answers settings-show (rice-settings checks it is this one, not an older version still open)
    Process { running: true; command: ["bash", "-c", "mkdir -p \"$HOME/.cache/rice\"; echo \"$PPID\" > \"$HOME/.cache/rice/settings-pid\""] }
    FileView {
        path: win.home + "/.cache/rice/settings-show"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: win.showReq(text())
        onLoadFailed: win.showPrimed = true
    }

    readonly property string home: Quickshell.env("HOME")
    // the tour is on: the rest of the screen goes dark (dimWin below)
    property bool tourOn: false
    function startTour() { page = 0; tour.start() }

    function closeNow() { visible = false }
    // pages are made when you go to them; the first search makes all of them (search looks inside every page)
    property bool searchWanted: false
    property string lastQuery: ""
    // the search keeps what it found (texts and places, never the pages): once it has seen them all they may go again
    property bool indexFull: false
    Timer { id: searchEnd; interval: 20000; onTriggered: { if (win.lastQuery.trim() !== "") return; if (win.searchWanted) { win.buildIndex(); win.indexFull = true }; win.searchWanted = false } }
    // a page was let go (PageSlot.qml): its memory is given back once things are calm
    function freed() { gcT.restart() }
    Timer { id: gcT; interval: 1200; onTriggered: gc() }
    function pageLoaded() { if (!searchWanted) return; searchIndex = []; if (lastQuery.trim() !== "") pageAgain.restart() }
    Timer { id: pageAgain; interval: 120; onTriggered: win.runSearch(win.lastQuery) }

    // ---------- search: every setting on every page, found by its name, its section, its page or its text ----------
    property var results: []
    property int searchSel: 0
    property var searchIndex: []
    Connections { target: I18n; function onLangChanged() { win.searchIndex = []; win.indexFull = false } }
    readonly property var synonyms: ({
        colour: ["color"], colors: ["color", "theme", "scheme"],
        glass: ["glass", "blur"], frosted: ["glass", "blur"], transparent: ["opacity", "transparency"], transparency: ["opacity", "transparency"], seethrough: ["opacity"],
        round: ["rounding", "radius", "round"], corners: ["rounding", "corner"], lock: ["lock", "idle"],
        sound: ["sound", "sfx", "volume"], sounds: ["sound", "sfx"], sfx: ["sound", "sfx"], music: ["music", "welcome"],
        volume: ["volume", "sound"], mouse: ["cursor", "pointer"], pointer: ["cursor", "pointer"], font: ["font", "text"],
        fonts: ["font"], gap: ["gaps", "gap"], anim: ["animation"], animations: ["animation"], notification: ["notification", "popup"],
        popup: ["popup", "notification"], popups: ["popup", "notification"], keyboard: ["keybind", "bind", "key", "layout", "keyboard"],
        shortcut: ["keybind", "bind", "shortcut"], shortcuts: ["keybind", "bind"], screen: ["screen", "monitor", "display"],
        keybind: ["keybinds", "keys"], keybinds: ["keybinds", "keys"], hotkey: ["keybinds", "keys"], hotkeys: ["keybinds", "keys"],
        terminal: ["terminal", "shell"], kitty: ["terminal"], foot: ["terminal"], alacritty: ["terminal"], ghostty: ["terminal"],
        neofetch: ["fastfetch"], fetch: ["fastfetch"], zsh: ["shell"], bash: ["shell"], fish: ["shell"], prompt: ["shell"],
        monitor: ["monitor", "screen", "display"], dark: ["dark", "black", "theme"], wallpaper: ["wallpaper", "background"],
        background: ["background", "wallpaper"], top: ["top", "position"], bottom: ["bottom", "position"],
        place: ["position"], where: ["position"], size: ["size", "width", "height", "scale"], big: ["size", "scale"],
        speed: ["speed", "animation"], fast: ["speed"], slow: ["speed", "light", "performance"], lag: ["light", "performance"], laggy: ["light", "performance"], performance: ["light", "performance"], power: ["power", "battery"], wifi: ["wi-fi", "wifi", "network"],
        launcher: ["launcher", "apps"], rofi: ["launcher"], record: ["record", "recorder", "recording"], recording: ["record", "recorder"], video: ["record", "recorder", "video"], desktop: ["widgets", "widget"], widget: ["widgets", "widget"], hide: ["auto-hide", "hide"], apps: ["apps", "rofi", "dock"], game: ["gaming"], games: ["gaming"], layout: ["layout", "keyboard"], color: ["color", "role", "theme"], switch: ["switch", "icons"], slider: ["slider", "thickness"], wavy: ["wavy", "progress"], spring: ["spring", "motion"],
        minimal: ["minimal"], minimalist: ["minimal"], square: ["minimal", "square"], frame: ["minimal", "frame"], border: ["minimal", "frame", "border"], borders: ["minimal", "frame", "border"], dwm: ["minimal"], lilith: ["minimal"], flat: ["minimal", "flat"]
    })
    function buildIndex() {
        const out = []
        const slots = pagesHolder.children
        for (let i = 0; i < slots.length; i++) {
            const sl = slots[i]
            if (sl.idx === undefined) continue
            const pg = win.pages[sl.idx]
            // only pages you can go to: one that is gone, or in no group of the rail, is never found
            if (!pg || pg.name === "" || (sl.idx !== 0 && !win.navTree.some(n => n.pages && n.pages.indexOf(sl.idx) >= 0))) continue
            out.push({ page: sl.idx, label: I18n.t(pg.name), section: "", desc: I18n.t("Page"), pageName: I18n.t(pg.name), path: null, kind: "page" })
            const ctx = { section: "" }
            // path: the indexes of the item from the slot down, never the item itself. Settings may be made again
            // (a search makes every page, a visit to a tab too), so a hit kept as an item would read a destroyed
            // object later and crash (Quickshell #21)
            const walk = function(it, path) {
                const kids = it.children || []
                for (let k = 0; k < kids.length; k++) {
                    const c = kids[k], p = path.concat([k])
                    if (c.objectName === "noindex") continue      // a greeting is not a setting
                    if (c.sub !== undefined && c.text !== undefined && c.topPadding !== undefined && typeof c.text === "string") {
                        ctx.section = c.text
                        if (c.text.length) out.push({ page: sl.idx, label: c.text, section: "", desc: c.sub || "", pageName: I18n.t(pg.name), path: p, kind: "section" })
                        continue
                    }
                    if (c.reserved !== undefined && c.label !== undefined && typeof c.label === "string" && c.label.length) {
                        out.push({ page: sl.idx, label: c.label, section: ctx.section, desc: c.desc || "", pageName: I18n.t(pg.name), path: p, kind: "row" })
                        continue
                    }
                    // a heading made with a plain title text: it names the section too
                    if (c.kind === "title" && typeof c.text === "string" && c.text.length > 1 && c.text.length < 40 && c.font && c.font.pixelSize >= 15) {
                        ctx.section = c.text
                        continue
                    }
                    // a setting with its own layout (like the clock fonts): its 14 px name counts too
                    if (c.kind === "body" && typeof c.text === "string" && c.font && c.font.pixelSize === 14 && !c.font.bold
                            && c.text.length > 2 && c.text.length < 40 && c.text.indexOf("<") < 0) {
                        out.push({ page: sl.idx, label: c.text, section: ctx.section, desc: "", pageName: I18n.t(pg.name), path: path, kind: "row" })
                    }
                    walk(c, p)
                }
            }
            walk(sl, [])
        }
        // the same setting twice (a page that keeps two copies of a part): once is enough
        const seen = {}
        searchIndex = out.filter(e => { const k = e.page + "|" + e.label + "|" + e.section; if (seen[k]) return false; seen[k] = true; return true })
    }
    function runSearch(q) {
        lastQuery = q
        if (q.trim() !== "" && !indexFull) searchWanted = true
        searchEnd.restart()
        q = q.trim().toLowerCase()
        searchSel = 0
        if (!q.length) { results = []; return }
        if (!searchIndex.length) buildIndex()
        const toks = q.split(/\s+/).filter(t => t.length)
        const scored = []
        for (const e of searchIndex) {
            const L = e.label.toLowerCase(), S = e.section.toLowerCase(), P = e.pageName.toLowerCase(), D = e.desc.toLowerCase()
            let score = 0, ok = true
            for (const t of toks) {
                const alts = [t].concat(win.synonyms[t] || [])
                let best = 0
                for (const a of alts) {
                    const w = a === t ? 1 : 0.8
                    if (L.startsWith(a) || L.indexOf(" " + a) >= 0) best = Math.max(best, 7 * w)
                    else if (L.indexOf(a) >= 0) best = Math.max(best, 5 * w)
                    if (S.indexOf(a) >= 0) best = Math.max(best, 3 * w)
                    if (P.indexOf(a) >= 0) best = Math.max(best, 3 * w)
                    if (D.indexOf(a) >= 0) best = Math.max(best, 1.5 * w)
                }
                if (best === 0) { ok = false; break }
                score += best
            }
            if (!ok) continue
            if (e.kind === "page") score += 1
            if (L === q) score += 6
            scored.push({ e: e, s: score })
        }
        scored.sort((a, b) => (b.s - a.s) || (a.e.label.length - b.e.label.length))
        results = scored.slice(0, 40).map(x => x.e)
    }
    // the item a search hit points at, read again from the page as it is now
    function itemAt(slot, path) {
        let it = slot
        for (let i = 0; i < path.length && it; i++) it = (it.children || [])[path[i]]
        return it || null
    }
    function openResult(r) {
        if (!r) return
        Sfx.play("select")
        searchIn.text = ""
        card.forceActiveFocus()
        page = r.page
        jumpTo.pg = r.page; jumpTo.path = r.path; jumpTo.restart()
    }
    // after the page has changed: scroll to the setting and light it up for a moment
    Timer {
        id: jumpTo
        property int pg: -1
        property var path: null
        interval: 380
        onTriggered: {
            let slot = null
            const l = pagesHolder.children
            for (let i = 0; i < l.length; i++) if (l[i].idx === jumpTo.pg) slot = l[i]
            const it = slot && jumpTo.path ? itemAt(slot, jumpTo.path) : null
            if (!it) return
            let f = it.parent
            while (f && f.contentY === undefined) f = f.parent
            if (f) {
                const y = it.mapToItem(f.contentItem, 0, 0).y
                f.contentY = Math.max(0, Math.min(f.contentHeight - f.height, y - 30))
            }
            Qt.createQmlObject('import QtQuick; Rectangle { anchors.fill: parent; anchors.margins: -3; radius: M3.sq ? 0 : ((parent.radius !== undefined ? parent.radius : 8) + 3); color: "transparent"; border.width: 2; border.color: "#F6F5F4"; opacity: 0; z: 50;' +
                ' SequentialAnimation on opacity { running: true; NumberAnimation { to: 1; duration: 220 } PauseAnimation { duration: 500 } NumberAnimation { to: 0.35; duration: 260 } NumberAnimation { to: 1; duration: 260 } PauseAnimation { duration: 500 } NumberAnimation { to: 0; duration: 600 } ScriptAction { script: destroy() } } }', it, "searchFlash")
        }
    }
    property int page: 0
    function showWhatsNew() { newVersion.showNow() }
    // rice-settings PAGE: open on that page (the Settings card of the dashboard uses it)
    Process {
        command: ["bash", "-c", "f=\"$HOME/.cache/rice/settings-page\"; if [ -f \"$f\" ]; then cat \"$f\"; rm -f \"$f\"; " +
                  "elif grep -q '\"state\": \"running\"' \"$HOME/.cache/rice/update-live.json\" 2>/dev/null && kill -0 \"$(sed -n 's/.*\"pid\": \\([0-9]*\\).*/\\1/p' \"$HOME/.cache/rice/update-live.json\")\" 2>/dev/null; then echo 35; fi"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const n = parseInt(text.trim())
                if (!isNaN(n) && n >= 0 && n < win.pages.length && win.pages[n].name !== "") win.page = n
            }
        }
    }
    property string status: ""
    property string colorMode: "auto"
    property var dst: ({ widgets: {}, clock: {}, dock: {}, lock: {} })
    property string osName: "Linux"
    property var osIds: ["linux"]
    // distro logo from the Nerd Font "font logos" set (NixOS logo on NixOS, Arch logo on Arch, ...)
    readonly property var osGlyphs: ({
        nixos: "\uf313", arch: "\uf303", archarm: "\uf303", cachyos: "\uf385", endeavouros: "\uf322", manjaro: "\uf312",
        garuda: "\uf303", ubuntu: "\uf31b", fedora: "\uf30a", nobara: "\uf380", bazzite: "\uf30a", ultramarine: "\uf30a", debian: "\uf306", opensuse: "\uf314", gentoo: "\uf30d",
        void: "\uf32e", alpine: "\uf300", linuxmint: "\uf30e", pop: "\uf32a"
    })
    function osGlyph() {
        for (let i = 0; i < osIds.length; i++) if (osGlyphs[osIds[i]] !== undefined) return osGlyphs[osIds[i]]
        return "\uf17c"
    }
    readonly property string userName: Quickshell.env("USER")
    // the profile picture changed (Account and the sidebar read it again)
    property int faceRev: 0
    function pickFace() { faceBox.show() }
    readonly property bool slim: width < 900                  // a small window: the side is only the signs
    readonly property int railW: slim ? 82 : 252
    readonly property int railStep: 48
    Binding { target: M3; property: "group"; value: win.curRailIdx }
    // rice-effects: blur and transparency are off right now
    property bool flat: false
    // Hyprland's blur off (its own setting, not the shell's): the window stays nearly solid, so the desktop's widgets
    // do not show through it sharp (V4.84: a big clock and the weather could be read through the pages)
    property bool noBlur: false
    // how see-through the shell is (Glass & blur; rice-glass): this window goes with it, but stays readable
    property real glass: 0.8
    Behavior on glass { NumberAnimation { duration: 240 } }
    FileView { path: win.home + "/.config/rice/glass.json"; watchChanges: true; printErrors: false; onFileChanged: reload()
        onLoaded: { try { const j = JSON.parse(text()); if (j.alpha !== undefined) win.glass = Math.max(0.6, Math.min(1, Number(j.alpha) + 0.04)); if (j.blur === false) win.noBlur = true } catch (e) { } } }
    Process {
        running: !!Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
        command: ["bash", "-c", "hyprctl -j getoption decoration:blur:enabled 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); win.noBlur = j.int === 0 || j.bool === false } catch (e) { } } }
    }
    Process {
        id: flatProc
        command: ["bash", "-c", "[ -e \"$HOME/.cache/rice/flat\" ] && echo 1 || echo 0"]
        running: true
        stdout: StdioCollector { onStreamFinished: win.flat = text.trim() === "1" }
    }
    Timer { interval: 1500; running: win.visible; repeat: true; triggeredOnStart: true; onTriggered: if (!flatProc.running) flatProc.running = true }

    function dset(group, key, value) {
        const d = JSON.parse(JSON.stringify(dst))
        if (group === "widget") {
            if (!d.widgets[key]) d.widgets[key] = {}
            d.widgets[key].enabled = (value === "on")
        } else {
            if (!d[group]) d[group] = {}
            d[group][key] = (value === "on" || value === "off") ? (value === "on") : value
        }
        dst = d
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" \"$@\"", "_", group, key, String(value)])
        status = "Applied"
        drefresh.restart()
    }

    // one setting of a widget: wset ID KEY VALUE (visualizer color, clock font, focus minutes)
    function dwset(id, key, value) {
        const d = JSON.parse(JSON.stringify(dst))
        if (id === "clock") { if (!d.clock) d.clock = {}; d.clock[key] = value }
        else { if (!d.widgets[id]) d.widgets[id] = {}; d.widgets[id][key] = value }
        dst = d
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" wset \"$1\" \"$2\" \"$3\"", "_", id, key, String(value)])
        status = "Applied"
        drefresh.restart()
    }
    // widget style: shadow (DarkShadow's Shell), google, outline
    function setWidgetTheme(v) {
        const d = JSON.parse(JSON.stringify(dst)); d.widgetTheme = v; dst = d
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" widgets-theme \"$1\"", "_", v])
        status = "Widget style: " + v
    }
    // dark or light text and cards by the wallpaper behind each widget
    function setWidgetAdapt(on) {
        const d = JSON.parse(JSON.stringify(dst)); d.widgetAdapt = on; dst = d
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" widgets-adapt \"$1\"", "_", on ? "on" : "off"])
        status = "Adaptive colors " + (on ? "on" : "off")
    }

    function dreset() {
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" reset-pos"])
        status = "Widget positions reset"
        drefresh.restart()
    }

    Process {
        id: dstate
        command: ["bash", "-c", "\"$HOME/.local/bin/desktop-set\" state"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: { try { win.dst = JSON.parse(text) } catch (e) { } }
        }
    }
    Timer { id: drefresh; interval: 900; onTriggered: dstate.running = true }

    Process {
        id: osProc
        command: ["bash", "-c", ". /etc/os-release 2>/dev/null; printf '%s\\n%s\\n%s\\n' \"${NAME:-Linux}\" \"${ID:-linux}\" \"${ID_LIKE:-}\""]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.split("\n")
                if (p[0] && p[0].trim().length > 0) win.osName = p[0].trim()
                win.osIds = ((p[1] || "") + " " + (p[2] || "")).trim().toLowerCase().split(/\s+/)
            }
        }
    }

    // Hyprland or niri (the page of window settings is named after the one that runs)
    readonly property bool niri: !!Quickshell.env("NIRI_SOCKET")
    readonly property string wmLabel: niri ? "niri" : "Hyprland"
    // a page without a name is gone (its number stays, so the numbers of the others, which keys and scripts use, do not move)
    readonly property var pages: [
        { name: "Home", icon: "\uf015" },
        { name: "Sfx & sounds", icon: "\uf028" },
        { name: "Bar", icon: "\uf0c9" },
        { name: "", icon: "" },
        { name: wmLabel, icon: "\uf108" },
        { name: "Recorder", icon: "\uf03d" },
        { name: "Dynamic island", icon: "\uf017" },
        { name: "Launcher", icon: "\uf002" },
        { name: "Color theme", icon: "\udb80\udfd8" },
        { name: "Cursors", icon: "\uf245" },
        { name: "Notifications", icon: "\uf0f3" },
        { name: "Idle & Lockscreen", icon: "\uf023" },
        { name: "Widgets", icon: "\uf26c" },
        { name: "Glass & blur", icon: "\uf043" },
        { name: "Dock", icon: "\uf2d0" },
        { name: "", icon: "" },
        { name: "Gaming hub", icon: "\uf11b" },
        { name: "About", icon: "\uf05a" },
        { name: "Wallpaper", icon: "\uf03e" },
        { name: "Fonts", icon: "\uf031" },
        { name: "Motion", icon: "\uf1e6" },
        { name: "", icon: "" },
        { name: "", icon: "" },
        { name: "Keyboard", icon: "\uf11c" },
        { name: "", icon: "" },
        { name: "Windows", icon: "\uf2d0" },
        { name: "Language & region", icon: "\uf1ab" },
        { name: "", icon: "" },
        { name: "Monitors", icon: "\uf108" },
        { name: "Look & Feel", icon: "\uf120" },
        { name: "Keybinds", icon: "\uf11c" },
        { name: "Languages", icon: "\uf1ab" },
        { name: "", icon: "" },
        { name: "", icon: "" },
        { name: "Themes", icon: "\uf53f" },
        { name: "Update Center", icon: "\uf021" },
        { name: "Window rules", icon: "\uf2d2" },
        { name: "", icon: "" },          // 37: the toolbox, gone in V4.92 (the number stays: the pages after it keep theirs)
        { name: "", icon: "" },
        { name: "", icon: "" },       // 39 (V5.04)
        { name: "", icon: "" },       // 40 (V5.07)
        { name: "Care", icon: "\uf0f1" },          // 41 (V6.00)
        { name: "Infinite Desktop", icon: "\uf0b2" },          // 42 (V8.70)
        { name: "Performance overlay", icon: "\uf0e4" },      // 43 (V9.00)
        { name: "Keys on screen", icon: "\uf11c" },   // 44 (V9.00)
        { name: "", icon: "" },    // 45 (V6.60)
        { name: "", icon: "" }      // 46 (V6.60)
    ]


    // the sidebar: Home, then groups with an arrow (touch one to see its pages)
    readonly property var navTree: [
        { page: 0 },
        { sep: true },
        { group: "wall", name: "Wallpaper", icon: "\uf03e", sym: "wallpaper", pages: [18], caption: I18n.t("Wallpaper and the colors it gives") },
        { group: "look", name: "Appearance", icon: "\udb80\udfd8", sym: "palette", pages: [34, 8, 13, 19, 9, 14], caption: I18n.t("Themes, colors, glass and blur, fonts, cursors and the dock") },
        { group: "motion", name: "Motion", icon: "\uf1e6", sym: "animation", pages: [20], caption: I18n.t("How windows and Settings move") },
        { group: "desk", name: "Desktop", icon: "\uf108", sym: "desktop_windows", pages: [29, 12, 25, 36, 4, 42, 11], caption: I18n.t("Look & feel, widgets, windows, window rules, %1 and the lock screen", wmLabel) },
        { group: "bar", name: "Bar & launcher", icon: "\uf0c9", sym: "toolbar", pages: [2, 6, 7], caption: I18n.t("The bar, the dynamic island and the launcher") },
        { group: "snd", name: "Sound & language", icon: "\uf028", sym: "graphic_eq", pages: [1, 10, 26], caption: I18n.t("Sounds, notifications, language and region") },
        { group: "sys", name: "System", icon: "\uf013", sym: "settings", pages: [41, 30, 31, 28, 5, 23], caption: I18n.t("Care, keybinds, languages, monitors, recording and keyboard") },
        { group: "game", name: "Gaming", icon: "\uf11b", sym: "sports_esports", pages: [16, 43, 44], caption: I18n.t("Play without distractions") },
        { group: "about", name: "About", icon: "\uf05a", sym: "info", pages: [17], caption: I18n.t("Version, system and credits") },
        { group: "upd", name: "Update Center", icon: "\uf021", sym: "system_update_alt", pages: [35], caption: I18n.t("Get the newest version, right here") }
    ]
    // the navigation rail: Home, then one stop per group (Gaming hub and About are groups with one page)
    readonly property var rail: [{ gid: "", name: "Home", icon: "\uf015", sym: "home", pages: [0], caption: I18n.t("Your desktop at a glance") }]
        .concat(navTree.filter(function(n) { return n.group }).map(function(n) { return { gid: n.group, name: n.name, icon: n.icon, sym: n.sym, pages: n.pages, caption: n.caption } }))
    // the tour: where a group's stop on the rail is, and where an item is (in the window's card)
    function railRect(idx) {
        const i = railOf(idx)
        return { x: navFlick.x + 2, y: navFlick.y + i * railStep - 2 - navFlick.contentY, w: navFlick.width - 4, h: 50 }
    }
    function rectOf(item, pad) {
        const p = item.mapToItem(card, 0, 0), d = pad || 0
        return { x: p.x - d, y: p.y - d, w: item.width + 2 * d, h: item.height + 2 * d }
    }
    // the part of the screen the tour lights up outside this window (the Dynamic island)
    readonly property string tourSpot: tour.spot
    function railOf(idx) { for (let i = 0; i < rail.length; i++) if (rail[i].pages.indexOf(idx) >= 0) return i; return 0 }
    readonly property int curRailIdx: railOf(page)
    readonly property var curRail: rail[curRailIdx]
    property var lastIn: ({})
    function goRail(i) { const r = rail[i]; page = lastIn[i] !== undefined ? lastIn[i] : r.pages[0] }
    readonly property var navRows: {
        const out = []
        for (let i = 0; i < navTree.length; i++) {
            const n = navTree[i]
            if (n.sep) { out.push({ kind: "sep" }); continue }
            if (n.group) {
                out.push({ kind: "group", gid: n.group, name: n.name, icon: n.icon })
                for (let k = 0; k < n.pages.length; k++) out.push({ kind: "page", idx: n.pages[k], gid: n.group, child: true })
                continue
            }
            out.push({ kind: "page", idx: n.page, gid: "", child: false })
        }
        return out
    }
    readonly property var navGroups: navTree.filter(function(n) { return n.group }).map(function(n) { return n.group })
    property var navOpen: ({})
    function groupOf(idx) {
        for (let i = 0; i < navRows.length; i++) if (navRows[i].kind === "page" && navRows[i].idx === idx) return navRows[i].gid
        return ""
    }
    function toggleGroup(g) { const o = Object.assign({}, navOpen); o[g] = !(o[g] === true); navOpen = o }
    function openFor(idx) { const g = groupOf(idx); if (g !== "" && navOpen[g] !== true) { const o = Object.assign({}, navOpen); o[g] = true; navOpen = o } }
    // the row of a page; when its group is closed: the row of the group
    function navRowOf(idx) {
        let g = -1
        for (let i = 0; i < navRows.length; i++) {
            const r = navRows[i]
            if (r.kind === "page" && r.idx === idx) { if (navLayout.vis[i]) return i; g = r.gid; break }
        }
        if (g === -1) return -1
        for (let i = 0; i < navRows.length; i++) if (navRows[i].kind === "group" && navRows[i].gid === g) return i
        return -1
    }
    readonly property var navLayout: {
        const ys = [], hs = [], vis = [], gbg = {}
        let y = 0
        for (let i = 0; i < navRows.length; i++) {
            const r = navRows[i]
            if (r.kind === "sep") { ys.push(y + 4); hs.push(10); vis.push(true); y += 18; continue }
            if (r.kind === "page" && r.child) {
                if (navOpen[r.gid] !== true) { ys.push(y); hs.push(38); vis.push(false); continue }
                if (!gbg[r.gid]) gbg[r.gid] = { y: y, h: 0 }
                ys.push(y); hs.push(38); vis.push(true)
                gbg[r.gid].h += 40
                y += 40
                continue
            }
            ys.push(y); hs.push(44); vis.push(true)
            y += 48
            // a little air under an open group
            if (r.kind === "group" && navOpen[r.gid] === true) y += 3
        }
        return { ys: ys, hs: hs, vis: vis, gbg: gbg, total: y }
    }
    // where the next page comes from (Material 3 shared axis): tabs of one group slide sideways,
    // another group comes up or down like the rail
    property int prevPage: 0
    property int navX: 0
    property int navY: 0
    function navFrom(a, b) {
        const ra = railOf(a), rb = railOf(b)
        if (ra === rb) {
            const l = rail[ra].pages
            navX = l.indexOf(b) >= l.indexOf(a) ? 1 : -1; navY = 0
        } else { navX = 0; navY = rb >= ra ? 1 : -1 }
    }
    // the back arrow in the header: the pages you came through
    property var hist: []
    property int railTip: -1
    property real railTipY: 0
    property bool goingBack: false
    function goBack() {
        if (hist.length === 0) { page = 0; return }
        const h = hist.slice(); const p = h.pop(); hist = h
        goingBack = true; page = p; goingBack = false
    }
    onPageChanged: { been[page] = true; if (!goingBack && prevPage !== page) { const h = hist.concat([prevPage]); hist = h.slice(-30) } navFrom(prevPage, page); prevPage = page; openFor(page); const n = Object.assign({}, lastIn); n[railOf(page)] = page; lastIn = n }
    Component.onCompleted: { openFor(page); Prefs.shown = !startHidden; if (startHidden) park() }

    readonly property string hyprTool: home + "/.local/bin/hypr-set"
    property var hv: ({})
    property var hb: ({ mode: "wallpaper", active: "#F6F5F4", inactive: "#444444" })
    property var ha: ({ enabled: true, speed: 100 })
    property int hShadowInt: 60

    // V8.40: one after another, in the order you set them (each was its own program: two quick ones could land the wrong
    // way round), and only the last value of the same setting while others wait
    property var hq: []
    property int hTurn: 0                 // counts what you set, so an answer from before it is not shown
    function hrun(args, msg) {
        const a = args.map(x => String(x)), same = x => a[0] === "set" ? x[0] === "set" && x[1] === a[1] : false
        hq = hq.filter(x => !same(x)).concat([a])
        hTurn++
        if (msg) status = msg
        hnext()
    }
    function hnext() {
        if (hproc.running) return
        if (!hq.length) { hrefresh.restart(); return }
        const a = hq[0]; hq = hq.slice(1)
        hproc.command = [hyprTool].concat(a)
        hproc.running = true
    }
    Process {
        id: hproc
        stderr: StdioCollector { id: herr }
        onExited: function(code) {
            if (code !== 0) win.status = I18n.t("This could not be applied: %1", herr.text.trim().split("\n").pop().slice(0, 90))
            win.hnext()
        }
    }

    function hset(key, value) {
        const v = Object.assign({}, hv)
        v[key] = value
        hv = v
        if (key === "decoration.blur.enabled") { noBlur = !value; Quickshell.execDetached([home + "/.local/bin/rice-glass", "note", value ? "on" : "off"]) }
        hrun(["set", key, String(value)], "Applied")
    }

    function setBorderMode(m) {
        const b = Object.assign({}, hb)
        b.mode = m
        hb = b
        hrun(["border-mode", m], "Borders: " + m)
    }

    function setBorderColor(which, hex) {
        const b = Object.assign({}, hb)
        b[which] = hex
        hb = b
        hrun(["border-color", which, hex], "Border color set")
    }

    function setAnimStyle(v) {
        const a = Object.assign({}, ha); a.style = v; ha = a
        hrun(["anim-style", v], "Motion: " + v)
    }
    function setAnim(k, v) {
        const a = Object.assign({}, ha)
        a[k] = v
        ha = a
        hrun([k === "enabled" ? "anim-enabled" : "anim-speed", k === "enabled" ? (v ? "on" : "off") : v], "Applied")
    }

    function setColorMode(m) {
        colorMode = m
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-colors\" mode \"$1\"", "_", m])
        let nm = m
        for (let i = 0; i < schemes.length; i++) if (schemes[i].key === m) nm = schemes[i].name
        status = "Colors: " + nm + " (applying...)"
    }

    property var schemes: []
    Process {
        id: schemeProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-colors\" list"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: { try { win.schemes = JSON.parse(text) } catch (e) { } }
        }
    }

    Process {
        id: modeProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-colors\" get"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: { const m = text.trim(); if (m.length > 0) win.colorMode = m }
        }
    }

    Process {
        id: hstate
        command: ["bash", "-c", "\"$HOME/.local/bin/hypr-set\" state"]
        running: true
        property int turn: 0
        onStarted: turn = win.hTurn
        stdout: StdioCollector {
            onStreamFinished: {
                if (hstate.turn !== win.hTurn) { hrefresh.restart(); return }     // you set something since
                try {
                    const j = JSON.parse(text)
                    if (j.opts) win.hv = j.opts
                    if (j.borders) win.hb = j.borders
                    if (j.anim) win.ha = j.anim
                    if (j.shadow_int !== undefined) win.hShadowInt = j.shadow_int
                } catch (e) { }
            }
        }
    }

    Timer { id: hrefresh; interval: 500; onTriggered: if (hstate.running) restart(); else hstate.running = true }


    Rectangle {
        id: card
        anchors.fill: parent
        // solid while blur and transparency are off (gaming mode)
        // see-through enough that the blur behind it shows (Hyprland: its window blur; niri: a window rule)
        color: win.flat ? M3.surface : M3.alpha(M3.surface, win.noBlur ? 0.97 : Math.min(1, win.glass + 0.04))
        Behavior on color { ColorAnimation { duration: 300 } }
        focus: true
        Keys.onEscapePressed: win.closeNow()
        // opening: fades in and settles from a touch smaller (Material 3 emphasized-decelerate)
        NumberAnimation on opacity { from: 0; to: 1; duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1] }
        NumberAnimation on scale { from: 0.965; to: 1; duration: 560; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1] }


        // ================= the side: you, the search, the groups =================
        // V9.1.2: a whole column with names, every group with its own color (a small window: only the signs)
        Item { id: railBg; x: 0; y: 0; width: win.railW; height: parent.height }

        // the page lies on a big rounded pane beside it, with its name on top
        Rectangle {
            id: pane
            x: win.railW
            y: 14
            width: parent.width - x - 14
            height: parent.height - 28
            radius: M3.sq ? 0 : (Math.round(32 * M3.shapeK))
            color: win.flat ? M3.surfaceLow : M3.alpha(M3.surfaceLow, win.noBlur ? 0.98 : Math.min(1, win.glass + 0.08))
            border.width: M3.sq ? 1 : 0
            border.color: M3.outlineVariant
            Behavior on color { ColorAnimation { duration: 300 } }
        }

        // you: your picture and your name (a click changes the picture)
        Item {
            id: profile
            x: win.slim ? (win.railW - width) / 2 : 20
            y: 22
            width: 46
            height: 46
            Blob {
                anchors.fill: parent
                kind: Prefs.accentShape
                color: M3.primary
                rotation: avm.containsMouse ? 120 : 0
                Behavior on rotation { NumberAnimation { duration: 900; easing.type: Easing.OutBack } }
            }
            T { anchors.centerIn: parent; text: win.userName.length ? win.userName[0].toUpperCase() : "?"; font.pixelSize: 19; font.bold: true; color: M3.inkPrimary }
            RoundImage {
                id: avImg
                anchors.fill: parent
                source: "file://" + win.home + "/.face"
                visible: ok
            }
            Rectangle {
                anchors.fill: parent
                radius: M3.sq ? 0 : (width / 2)
                color: Qt.rgba(0, 0, 0, 0.5)
                opacity: avm.containsMouse ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 160 } }
                Icon { anchors.centerIn: parent; name: "edit"; glyph: "\uf040"; size: 17; color: "white" }
            }
            scale: avm.pressed ? 0.94 : (avm.containsMouse ? 1.05 : 1)
            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
        }
        Column {
            visible: !win.slim
            x: profile.x + profile.width + 13; anchors.verticalCenter: profile.verticalCenter; width: win.railW - x - 14; spacing: 1
            T { kind: "title"; width: parent.width; elide: Text.ElideRight; text: win.userName.length ? win.userName[0].toUpperCase() + win.userName.slice(1) : ""; font.pixelSize: 17; font.weight: Font.Bold }
            T { width: parent.width; elide: Text.ElideRight; text: "DarkShadowShell"; font.pixelSize: 12; color: M3.inkDim }
        }
        MouseArea { id: avm; x: profile.x; y: profile.y; width: win.slim ? 46 : win.railW - 40; height: 46; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor; onClicked: faceBox.show() }
        Timer { id: faceReload; interval: 400; onTriggered: { avImg.source = ""; avImg.source = "file://" + win.home + "/.face" } }

        Flickable {
            id: navFlick
            x: 0
            y: win.slim ? 86 : 144
            width: win.railW
            height: parent.height - y - 14
            contentWidth: width
            contentHeight: railCol.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            WheelScroll { flick: navFlick }
            // where you are: one pill that glides from group to group and takes its color
            Rectangle {
                x: win.slim ? (win.railW - width) / 2 : 12
                width: win.slim ? 54 : win.railW - 24; height: 46
                radius: M3.sq ? 0 : (win.slim ? 18 * M3.shapeK : 23 * M3.shapeK)
                color: M3.tone.box
                y: win.curRailIdx * win.railStep
                Behavior on y { NumberAnimation { duration: M3.d(M3.bouncy ? 460 : 340); easing.type: M3.bouncy ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 0.9 * Prefs.bounce } }
                Behavior on color { ColorAnimation { duration: 260 } }
            }
            Column {
                id: railCol
                width: win.railW
                Repeater {
                    model: win.rail
                    delegate: Item {
                        id: ri
                        required property var modelData
                        required property int index
                        readonly property bool on: win.curRailIdx === index
                        readonly property var tn: M3.tones[index]
                        width: win.railW
                        height: win.railStep
                        Rectangle { x: 12; width: parent.width - 24; height: 46; radius: M3.sq ? 0 : 23 * M3.shapeK; color: M3.surfaceC; opacity: rim.containsMouse && !ri.on && !win.slim ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 140 } } }
                        Rectangle {
                            id: chip
                            x: win.slim ? (win.railW - width) / 2 : 19; y: 6
                            width: 34; height: 34
                            radius: M3.sq ? 0 : (ri.on ? 17 : 11 * M3.shapeK)
                            color: ri.on ? ri.tn.c : ri.tn.box
                            scale: rim.pressed ? 0.9 : (rim.containsMouse && !ri.on ? 1.08 : 1)
                            Behavior on radius { NumberAnimation { duration: M3.d(340); easing.type: M3.springy; easing.overshoot: 1.6 * Prefs.bounce } }
                            Behavior on color { ColorAnimation { duration: 220 } }
                            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Icon { anchors.centerIn: parent; name: ri.modelData.sym; glyph: ri.modelData.icon; size: 19; color: ri.on ? ri.tn.ink : ri.tn.inkBox }
                        }
                        T { visible: !win.slim; x: 66; y: 0; height: 46; verticalAlignment: Text.AlignVCenter; width: parent.width - x - 20; elide: Text.ElideRight; text: I18n.t(ri.modelData.name)
                            font.pixelSize: 14; font.weight: ri.on ? Font.Bold : Font.Medium; color: ri.on ? ri.tn.inkBox : M3.ink }
                        MouseArea { id: rim; width: parent.width; height: 46; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.goRail(ri.index)
                            onContainsMouseChanged: if (containsMouse && win.slim) { win.railTip = ri.index; win.railTipY = ri.mapToItem(card, 0, 4).y } else if (win.railTip === ri.index) win.railTip = -1 }
                    }
                }
            }
        }

        // a small window: the name of a group beside it while the pointer is on it
        Rectangle {
            readonly property var it: win.railTip >= 0 && win.railTip < win.rail.length ? win.rail[win.railTip] : null
            visible: it !== null
            x: win.railW - 4
            y: win.railTipY + 2
            z: 50
            height: 36
            width: tipT.implicitWidth + 28
            radius: M3.sq ? 0 : (18)
            color: M3.inverseSurface
            T { id: tipT; anchors.centerIn: parent; text: parent.it ? I18n.t(parent.it.name) : ""; font.pixelSize: 13; font.weight: Font.Medium; color: M3.surface }
        }

        // ================= the top of the pane: what this is, back, close =================
        Item {
            id: headSign
            x: pane.x + 22; y: pane.y + 20; width: 56; height: 56
            Blob { anchors.fill: parent; kind: Prefs.accentShape; color: M3.tone.c; rotation: win.curRailIdx * 45; Behavior on rotation { NumberAnimation { duration: M3.d(700); easing.type: Easing.OutBack; easing.overshoot: 1.2 } } }
            Icon { anchors.centerIn: parent; name: win.curRail.sym; glyph: win.curRail.icon; size: 26; color: M3.tone.ink }
        }
        Column {
            id: overline
            x: headSign.x + headSign.width + 16
            anchors.verticalCenter: headSign.verticalCenter
            width: Math.max(80, (win.slim ? searchBox.x : backBtn.x) - x - 16)
            T {
                id: pageTitle
                kind: "title"
                text: win.pages[win.page] ? I18n.t(win.pages[win.page].name) : ""
                font.pixelSize: 29
                font.weight: Font.Bold
                width: parent.width
                elide: Text.ElideRight
            }
            T { kind: "reading"; text: win.curRail.caption || ""; width: parent.width; elide: Text.ElideRight; font.pixelSize: 13; color: M3.inkDim }
        }
        component HeadBtn: Rectangle {
            id: hbn
            property string sym: ""
            property string gl: ""
            signal hit()
            width: 44; height: 44; radius: M3.sq ? 0 : (hbm.pressed ? 14 : 22)
            color: hbm.containsMouse ? M3.surfaceHighest : M3.surfaceHigh
            Behavior on radius { NumberAnimation { duration: 160 } }
            Behavior on color { ColorAnimation { duration: 140 } }
            Icon { anchors.centerIn: parent; name: hbn.sym; glyph: hbn.gl; size: 20; color: M3.ink }
            MouseArea { id: hbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hbn.hit() }
        }
        HeadBtn { id: closeBtn; anchors.right: pane.right; anchors.rightMargin: 20; y: pane.y + 20; sym: "close"; gl: "\u00d7"; onHit: win.closeNow() }
        HeadBtn { id: backBtn; anchors.right: closeBtn.left; anchors.rightMargin: 8; y: closeBtn.y; sym: "arrow_back"; gl: "\uf060"; onHit: win.goBack()
            opacity: win.page === 0 && win.hist.length === 0 ? 0.35 : 1 }

        // ---------- search anything (a search bar; results drop down under it) ----------
        Rectangle {
            id: searchBox
            x: win.slim ? backBtn.x - width - 8 : 14
            y: win.slim ? backBtn.y + 1 : 84
            width: win.slim ? Math.max(120, Math.min(210, parent.width * 0.24)) : win.railW - 28
            height: win.slim ? 42 : 46
            radius: M3.sq ? 0 : (height / 2)
            color: searchIn.activeFocus ? M3.surfaceHighest : M3.surfaceHigh
            border.width: searchIn.activeFocus ? 2 : 0; border.color: M3.primary
            Behavior on color { ColorAnimation { duration: 160 } }
            Icon { name: "search"; glyph: "\uf002"; size: 19; x: 15; anchors.verticalCenter: parent.verticalCenter; color: searchIn.activeFocus ? M3.primary : M3.inkDim }
            TextInput {
                id: searchIn
                objectName: "searchIn"
                x: 46; width: parent.width - 80
                anchors.verticalCenter: parent.verticalCenter
                color: M3.ink
                font.family: Fonts.family("body")
                font.pixelSize: 14
                clip: true
                selectByMouse: true
                onTextChanged: { if (activeFocus) Sfx.play("type"); win.runSearch(text) }
                Keys.onDownPressed: win.searchSel = Math.min(win.searchSel + 1, win.results.length - 1)
                Keys.onUpPressed: win.searchSel = Math.max(0, win.searchSel - 1)
                Keys.onReturnPressed: win.openResult(win.results[win.searchSel])
                Keys.onEnterPressed: win.openResult(win.results[win.searchSel])
                Keys.onEscapePressed: { text = ""; card.forceActiveFocus() }
            }
            T {
                x: 46; anchors.verticalCenter: parent.verticalCenter
                visible: searchIn.text.length === 0
                width: parent.width - 56; elide: Text.ElideRight
                text: I18n.t("Search settings")
                color: M3.inkDim; font.pixelSize: 14
            }
            Rectangle {
                visible: searchIn.text.length > 0
                width: 26; height: 26; radius: M3.sq ? 0 : (13)
                anchors.right: parent.right; anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                color: clrM.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                T { anchors.centerIn: parent; text: "×"; font.pixelSize: 16; color: M3.inkDim }
                MouseArea { id: clrM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: searchIn.text = "" }
            }
            MouseArea { anchors.fill: parent; z: -1; cursorShape: Qt.IBeamCursor; onClicked: searchIn.forceActiveFocus() }
        }

        // ================= tabs: the pages of this group =================
        Item {
            id: tabs
            readonly property var list: win.curRail.pages
            visible: list.length > 1
            x: pane.x + 18
            y: pane.y + 90
            width: pane.width - 36
            height: visible ? 44 : 0
            // many tabs (or a narrow window): they scroll sideways, the open one is kept in view
            Flickable {
                id: tabFlick
                anchors.fill: parent
                clip: true
                contentWidth: tabRow.width
                contentHeight: height
                flickableDirection: Flickable.HorizontalFlick
                boundsBehavior: Flickable.StopAtBounds
                Behavior on contentX { enabled: !tabWheel.active; NumberAnimation { duration: M3.d(320); easing.type: Easing.OutCubic } }
                WheelScroll { id: tabWheel; flick: tabFlick; horizontal: true }
                onWidthChanged: Qt.callLater(function() { tabFlick.keep(tabPill.it) })
                function keep(it) {
                    if (!it || contentWidth <= width) { contentX = 0; return }
                    contentX = Math.max(0, Math.min(contentWidth - width, it.x - (width - it.width) / 2))
                }
            // the pill under the open tab slides to it and stretches on the way
            Rectangle {
                id: tabPill
                // (the width of the row changes when its tabs are made: look again then)
                readonly property var it: {
                    const k = tabs.list.indexOf(win.page)
                    return tabRow.width >= 0 && k >= 0 && k < tabRow.children.length ? tabRow.children[k] : null
                }
                x: tabRow.x + (it ? it.x : 0)
                width: it ? it.width : 0
                y: 4
                height: 36
                radius: M3.sq ? 0 : (18)
                color: M3.tone.c
                Behavior on color { ColorAnimation { duration: 240 } }
                onItChanged: Qt.callLater(function() { tabFlick.keep(tabPill.it) })
                Behavior on x { NumberAnimation { duration: M3.d(M3.bouncy ? 440 : 340); easing.type: M3.bouncy ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 1.2 * Prefs.bounce } }
                Behavior on width { NumberAnimation { duration: M3.d(M3.bouncy ? 440 : 340); easing.type: M3.bouncy ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 1.2 * Prefs.bounce } }
            }
            Row {
                id: tabRow
                x: 0
                height: 44
                spacing: 6
                Repeater {
                    model: tabs.list
                    delegate: Item {
                        id: tb
                        readonly property bool on: win.page === modelData
                        width: tbt.implicitWidth + 36
                        height: 44
                        Rectangle { x: 0; y: 4; width: parent.width; height: 36; radius: M3.sq ? 0 : (18); color: tb.on ? "transparent" : tbm.containsMouse ? M3.surfaceHighest : M3.surfaceC
                            Behavior on color { ColorAnimation { duration: 140 } } }
                        T {
                            id: tbt
                            anchors.centerIn: parent
                            text: I18n.t(win.pages[modelData].name)
                            font.pixelSize: 14
                            font.weight: tb.on ? Font.DemiBold : Font.Medium
                            color: tb.on ? M3.tone.ink : M3.inkDim
                            Behavior on color { ColorAnimation { duration: 180 } }
                        }
                        MouseArea { id: tbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.page = modelData }
                    }
                }
            }
            }
        }

        Item {
            id: pagesHolder
            x: pane.x
            y: tabs.visible ? pane.y + 140 : pane.y + 90
            width: pane.width
            height: pane.y + pane.height - y - 8
            clip: true


            PageSlot { nav: win; idx: 0; cur: win.page; HomePage { id: homePage; anchors.fill: parent; ctl: win } }
            PageSlot { nav: win; idx: 1; cur: win.page; file: "SoundsPage.qml" }
            PageSlot { nav: win; idx: 2; cur: win.page; file: "BarPage.qml" }
            PageSlot { nav: win; idx: 4; cur: win.page; file: "HyprlandPage.qml" }
            PageSlot { nav: win; idx: 5; cur: win.page; file: "RecorderPage.qml" }
            PageSlot { nav: win; idx: 6; cur: win.page; file: "IslandPage.qml" }
            PageSlot { nav: win; idx: 7; cur: win.page; file: "RofiPage.qml" }
            PageSlot { nav: win; idx: 8; cur: win.page; file: "ThemePage.qml" }
            PageSlot { nav: win; idx: 9; cur: win.page; file: "CursorsPage.qml" }
            PageSlot { nav: win; idx: 10; cur: win.page; file: "NotificationsPage.qml" }
            PageSlot { nav: win; idx: 11; cur: win.page; file: "IdlePage.qml" }
            PageSlot { nav: win; idx: 12; cur: win.page; file: "DesktopPage.qml" }
            PageSlot { nav: win; idx: 13; cur: win.page; file: "BlurPage.qml" }
            PageSlot { nav: win; idx: 14; cur: win.page; file: "InterfacePage.qml" }
            PageSlot { nav: win; idx: 16; cur: win.page; file: "GamingPage.qml" }
            PageSlot { nav: win; idx: 17; cur: win.page; file: "AboutPage.qml" }
            PageSlot { nav: win; idx: 18; cur: win.page; file: "WallpaperPage.qml" }
            PageSlot { nav: win; idx: 19; cur: win.page; file: "FontsPage.qml" }
            PageSlot { nav: win; idx: 20; cur: win.page; file: "MotionPage.qml" }
            PageSlot { nav: win; idx: 23; cur: win.page; file: "KeyboardPage.qml" }
            PageSlot { nav: win; idx: 25; cur: win.page; file: "WindowsPage.qml" }
            PageSlot { nav: win; idx: 26; cur: win.page; file: "RegionPage.qml" }
            PageSlot { nav: win; idx: 28; cur: win.page; file: "ScreenPage.qml" }
            PageSlot { nav: win; idx: 29; cur: win.page; file: "LookFeelPage.qml" }
            PageSlot { nav: win; idx: 30; cur: win.page; file: "KeybindsPage.qml" }
            PageSlot { nav: win; idx: 31; cur: win.page; file: "LanguagesPage.qml" }
            PageSlot { nav: win; idx: 34; cur: win.page; file: "ThemesPage.qml" }
            PageSlot { nav: win; idx: 41; cur: win.page; file: "CarePage.qml" }
            PageSlot { nav: win; idx: 35; cur: win.page; file: "UpdatePage.qml" }
            PageSlot { nav: win; idx: 42; cur: win.page; file: "CanvasPage.qml" }
            PageSlot { nav: win; idx: 43; cur: win.page; file: "HudPage.qml" }
            PageSlot { nav: win; idx: 44; cur: win.page; file: "KeysPage.qml" }
            PageSlot { nav: win; idx: 36; cur: win.page; file: "WindowRulesPage.qml" }
        }

        // results: the setting, and where it is (page > section). V8.30: the list lives: what still fits glides to its new
        // place, what does not slips away, new ones come in one after another, and the box grows with it
        ListModel { id: found }
        function keyOf(r) { return r.page + "|" + r.kind + "|" + r.label + "|" + (r.section || "") }
        function syncFound() {
            const want = win.results.map(card.keyOf), has = {}
            for (const k of want) has[k] = true
            for (let i = found.count - 1; i >= 0; i--) if (!has[found.get(i).k]) found.remove(i)
            let fresh = 0
            for (let i = 0; i < want.length; i++) {
                let at = -1
                for (let j = i; j < found.count; j++) if (found.get(j).k === want[i]) { at = j; break }
                if (at < 0) found.insert(i, { k: want[i], nth: fresh++ }); else if (at !== i) found.move(at, i, 1)
            }
        }
        Connections { target: win; function onResultsChanged() { card.syncFound() } }
        Rectangle {
            id: resultBox
            readonly property bool open: searchIn.text.length > 0
            property real p: open ? 1 : 0
            Behavior on p { NumberAnimation { duration: resultBox.open ? 380 : 180; easing.type: resultBox.open ? Easing.OutBack : Easing.InCubic; easing.overshoot: 1.1 } }
            visible: p > 0.01
            opacity: Math.min(1, p * 1.5)
            transformOrigin: win.slim ? Item.TopRight : Item.TopLeft; scale: 0.88 + 0.12 * p
            z: 50
            x: win.slim ? searchBox.x + searchBox.width - width : searchBox.x
            y: searchBox.y + searchBox.height + 8 - (1 - p) * 14
            width: 400
            readonly property real wantH: Math.min(parent.height - searchBox.y - searchBox.height - 28, win.results.length ? resultList.contentHeight + 16 : 116)
            height: wantH
            Behavior on height { enabled: resultBox.p > 0.5; NumberAnimation { duration: 340; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
            radius: M3.sq ? 0 : (M3.rL)
            color: M3.surfaceHigh
            border.width: 1
            border.color: M3.outlineVariant
            clip: true
        ListView {
            id: resultList
            x: 8; y: 8
            width: parent.width - 16
            height: resultBox.wantH - 16       // at once its full height (the box clips): rows below the edge come in like the others
            clip: true
            model: found
            currentIndex: win.searchSel
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
            WheelScroll { flick: resultList }
            highlightFollowsCurrentItem: false
            // the chosen one: a tonal pill that glides
            highlight: Rectangle { width: resultList.width; height: 54; radius: M3.sq ? 0 : 18; color: M3.secondaryContainer; y: Math.max(0, win.searchSel) * 56; Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1 } } }
            add: Transition { id: addT
                SequentialAnimation {
                    PropertyAction { property: "opacity"; value: 0 }
                    PauseAnimation { duration: Math.min(9, Math.max(0, addT.ViewTransition.index)) * 26 }
                    ParallelAnimation {
                        NumberAnimation { property: "opacity"; to: 1; duration: 200 }
                        NumberAnimation { property: "x"; from: 36; to: 0; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                        NumberAnimation { property: "scale"; from: 0.9; to: 1; duration: 340; easing.type: Easing.OutCubic } } } }
            remove: Transition { ParallelAnimation { NumberAnimation { property: "opacity"; to: 0; duration: 130 } NumberAnimation { property: "scale"; to: 0.86; duration: 150; easing.type: Easing.InCubic } } }
            displaced: Transition { NumberAnimation { property: "y"; duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 } NumberAnimation { property: "x"; to: 0; duration: 200 } }
            move: displaced
            delegate: Item {
                id: hit
                required property int index
                required property string k
                readonly property var r: { const l = win.results; for (let i = 0; i < l.length; i++) if (card.keyOf(l[i]) === k) { keep = l[i]; return l[i] } return keep || ({ label: "", kind: "" }) }
                property var keep: null                     // while it slips away it keeps its words
                readonly property bool sel: index === win.searchSel
                width: resultList.width; height: 54
                Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38; radius: M3.sq ? 0 : (hit.sel ? 13 : 19); color: hit.sel ? M3.primary : M3.surfaceHighest
                    Behavior on radius { NumberAnimation { duration: 240; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } }
                    Icon { anchors.centerIn: parent; size: 18; color: hit.sel ? M3.inkPrimary : M3.inkDim; glyph: "\uf002"
                        name: Symbols.of(I18n.en(hit.r.label || "")) || Symbols.of(I18n.en(hit.r.section || "")) || (win.pages[hit.r.page] ? Symbols.of(win.pages[hit.r.page].name) : "") || "tune" } }
                Column {
                    x: 58; width: parent.width - 70
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    // what you typed stands out
                    T { textFormat: Text.StyledText; text: card.lit(hit.r.label || "", win.lastQuery); font.pixelSize: 14; font.weight: hit.sel ? Font.DemiBold : Font.Medium; width: parent.width; elide: Text.ElideRight; color: hit.sel ? M3.inkSecondaryC : M3.ink }
                    T {
                        text: hit.r.kind === "page" ? I18n.t("Page") : ((hit.r.pageName || "") + (hit.r.section && hit.r.section !== hit.r.label ? "  \u203a  " + hit.r.section : ""))
                        font.pixelSize: 11; color: M3.inkDim; width: parent.width; elide: Text.ElideRight
                    }
                }
                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onPositionChanged: win.searchSel = hit.index; onClicked: win.openResult(hit.r) }
            }
        }
            // nothing fits
            Row {
                visible: opacity > 0.01; opacity: win.results.length === 0 && resultBox.open ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 260 } }
                x: 18; anchors.verticalCenter: parent.verticalCenter; spacing: 16
                Item { width: 56; height: 56; anchors.verticalCenter: parent.verticalCenter
                    Blob { anchors.fill: parent; kind: Prefs.accentShape; color: M3.secondaryContainer; RotationAnimator on rotation { from: 0; to: 360; duration: 9000; loops: Animation.Infinite; running: resultBox.open && win.results.length === 0 } }
                    Icon { anchors.centerIn: parent; name: "search_off"; glyph: "\uf002"; size: 24; color: M3.inkSecondaryC } }
                T { anchors.verticalCenter: parent.verticalCenter; width: 280; text: I18n.t("Nothing found. Try other words, like \"blur\" or \"bar position\"."); wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.inkDim }
            }
        }
        function esc(t) { return t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;") }
        function lit(t, q) {
            const w = (q || "").trim().toLowerCase().split(/\s+/)[0]
            const i = w ? t.toLowerCase().indexOf(w) : -1
            return i < 0 ? esc(t) : esc(t.slice(0, i)) + "<font color='" + M3.primary + "'><b>" + esc(t.slice(i, i + w.length)) + "</b></font>" + esc(t.slice(i + w.length))
        }


        // ---------- your profile picture (click it in the sidebar) ----------
        FacePicker { id: faceBox; onChanged: { faceReload.restart(); win.faceRev++ } }

        // ---------- V5.03: what is new (once after an update; Update Center shows it again) ----------
        WhatsNew { id: whatsNew; objectName: "whatsNew" }
        // V8.30: the welcome to a new version, with a walk through it; without one, the list above
        NewVersion { id: newVersion; onList: whatsNew.showNow() }

        // ---------- the tour (after the welcome intro, or rice-welcome tour) ----------
        Tour {
            id: tour
            objectName: "tour"
            onFinished: { card.forceActiveFocus(); win.tourOn = false }
            onActiveChanged: if (active) win.tourOn = true
            nav: win
            steps: [
                { title: I18n.t("Welcome to %1", "DarkShadowShell Reimagined"), art: "welcome", icon: "waving_hand", page: 0,
                  body: I18n.t("A one-minute tour: where things are on your desktop and in Settings. Enter or the arrow keys move on, Esc ends it.") },
                { title: I18n.t("The Dynamic island"), art: "island", spot: "island", icon: "smart_display",
                  body: I18n.t("The pill in the middle of your bar. It shows the time and the weather, and grows for music, the volume, workspace changes, recordings and notifications.") },
                { title: I18n.t("Click the island for more"), art: "islandCard", spot: "island", icon: "touch_app",
                  body: I18n.t("A left click opens Today (calendar and weather), a right click System (CPU, GPU and memory, live). About and Music are tabs inside. Scroll over the island to change the volume.") },
                { title: I18n.t("Find anything"), r: 15, icon: "search",
                  body: I18n.t("Type what you want to change, like \"blur\", \"bar position\" or \"terminal\", and jump right to it."),
                  rect: function() { return { x: searchBox.x - 5, y: searchBox.y - 5, w: searchBox.width + 10, h: searchBox.height + 10 } } },
                { title: I18n.t("Every part has a place"), r: 18, icon: "menu",
                  body: I18n.t("Wallpaper, Appearance, Motion, Desktop, Bar, Sound, System, Gaming and About. Each one has a few tabs at the top."),
                  rect: function() { return { x: navFlick.x - 6, y: navFlick.y - 6, w: navFlick.width + 12, h: Math.min(navFlick.height, railCol.height) + 12 } } },
                { title: I18n.t("Bar & launcher"), page: 2, r: 14, icon: "toolbar",
                  body: I18n.t("The bar's look and place, its modules, the Dynamic island's own settings (what it shows, what a click opens) and the app launcher (%1).", win.niri ? "Super + D" : "Super + R"),
                  rect: function() { return win.railRect(2) } },
                { title: I18n.t("Wallpaper and colors"), page: 18, r: 14, icon: "wallpaper",
                  body: I18n.t("Super + W picks a wallpaper, and the colors of everything follow it. Appearance has the themes, colors, fonts and cursors."),
                  rect: function() { return win.railRect(18) } },
                { title: I18n.t("Desktop: Look & Feel and widgets"), page: 29, r: 14, icon: "desktop_windows",
                  body: I18n.t("Look & Feel: your terminal, shell and fastfetch. Widgets: a clock, weather, music and more on the desktop (Super + Alt + W moves them). Windows: gaps, borders, corners."),
                  rect: function() { return win.railRect(29) } },
                { title: I18n.t("Every key in one place"), page: 30, r: 20, icon: "keyboard", art: "keys",
                  body: I18n.t("System > Keybinds lists all the keys, in groups, with a search. Start with these three. Super is the key with the Windows logo."),
                  rect: function() { return win.rectOf(pagesHolder, 4) } },
                { title: I18n.t("Gaming"), page: 16, r: 14, icon: "sports_esports",
                  body: I18n.t("One switch for games: no animations, blur or gaps while you play, and the game bar (Super + G)."),
                  rect: function() { return win.railRect(16) } },
                { title: I18n.t("This is you"), page: 0, r: 22, icon: "account_circle",
                  body: I18n.t("Click your picture to change it, it shows on the lock screen too."),
                  rect: function() { return { x: profile.x - 5, y: profile.y - 5, w: profile.width + 10, h: profile.height + 10 } } },
                { title: I18n.t("That's it!"), r: 20, icon: "celebration",
                  body: I18n.t("Open Settings any time with Super + U. The tour is in System > Keybinds (Show me around). Have fun with your desktop."),
                  rect: function() { return { x: closeBtn.x - 6, y: closeBtn.y - 6, w: closeBtn.width + 12, h: closeBtn.height + 12 } } }
            ]
        }
        Process {
            // the welcome intro leaves this file behind when it opens Settings
            id: tourCheck
            running: true
            command: ["bash", "-c", "f=\"$HOME/.cache/rice/settings-tour\"; [ -e \"$f\" ] && rm -f \"$f\" && echo 1 || echo 0"]
            stdout: StdioCollector { onStreamFinished: if (text.trim() === "1") tourDelay.start() }
        }
        Timer { id: tourDelay; interval: 650; onTriggered: { win.page = 0; tour.start() } }

        // the click sound for everything clickable in Settings (Sfx & sounds)
        SfxTap {}

        // what just happened: "Up to date", "Applied" ...
        Toast { anchors.right: parent.right; anchors.rightMargin: 30; anchors.bottom: parent.bottom; anchors.bottomMargin: 30; z: 60; onActed: win.page = 35 }
    }
}

// ---------- during the tour: the whole screen goes dark (wallpaper, bar, widgets), only Settings stays lit ----------
PanelWindow {
    id: dimWin
    readonly property bool want: win.tourOn
    // where the Settings window is on this monitor (hyprctl), plus a little room for its border
    property real hx: 0
    property real hy: 0
    property real hw: 0
    property real hh: 0
    property real k: 0
    visible: k > 0.01
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-tour-dim"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // clicks on the dark part go nowhere, clicks on Settings go to Settings
    mask: Region { item: dimAll; Region { item: dimHole; intersection: Intersection.Subtract } }
    Item { id: dimAll; anchors.fill: parent }
    Item { id: dimHole; x: dimWin.hx; y: dimWin.hy; width: dimWin.hw; height: dimWin.hh }

    onWantChanged: { dimK.to = want ? 1 : 0; dimK.restart(); if (want) dimWhere.running = true }
    NumberAnimation { id: dimK; target: dimWin; property: "k"; duration: 420; easing.type: Easing.OutCubic }
    Process {
        id: dimWhere
        // "MONITOR x y w h" of the Settings window (Hyprland or niri), relative to its monitor
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-wm\" window 'Rice Settings'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const w = text.trim().split(" ")
                if (w.length < 5) return
                for (let j = 0; j < Quickshell.screens.length; j++)
                    if (Quickshell.screens[j].name === w[0]) dimWin.screen = Quickshell.screens[j]
                dimWin.hx = Number(w[1]) - 3; dimWin.hy = Number(w[2]) - 3
                dimWin.hw = Number(w[3]) + 6; dimWin.hh = Number(w[4]) + 6
            }
        }
    }
    // follow the window if it is moved during the tour
    Timer { interval: 500; repeat: true; running: dimWin.want; onTriggered: if (!dimWhere.running) dimWhere.running = true }

    // the tour can light the Dynamic island too (in the middle of the bar, at the top or the bottom)
    property var bar: ({})
    readonly property bool spotOn: win.tourSpot === "island"
    property real sk: 0
    Behavior on sk { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
    onSpotOnChanged: { sk = spotOn ? 1 : 0; if (spotOn) barProc.running = true }
    Process {
        id: barProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-bar\" state 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { try { dimWin.bar = JSON.parse(text) } catch (e) { } } }
    }
    readonly property real iw: 460 * sk
    readonly property real ih: ((bar.height ? bar.height : 38) + 26) * sk
    readonly property real ix: (width - iw) / 2
    readonly property real iy: bar.position === "bottom" ? height - ih - 4 : 4
    onIwChanged: shade.requestPaint()
    onHxChanged: shade.requestPaint()
    onHyChanged: shade.requestPaint()
    onHwChanged: shade.requestPaint()
    onHhChanged: shade.requestPaint()

    Canvas {
        id: shade
        anchors.fill: parent
        opacity: dimWin.k
        function hole(c, x, y, w, h, r) {
            if (w <= 0 || h <= 0) return
            r = Math.min(r, w / 2, h / 2)
            c.moveTo(x + r, y); c.arcTo(x + w, y, x + w, y + h, r); c.arcTo(x + w, y + h, x, y + h, r)
            c.arcTo(x, y + h, x, y, r); c.arcTo(x, y, x + w, y, r); c.closePath()
        }
        onPaint: {
            const c = getContext("2d")
            c.reset()
            c.fillStyle = Qt.rgba(0, 0, 0, 0.88)
            c.fillRule = Qt.OddEvenFill
            c.beginPath()
            c.rect(0, 0, width, height)
            hole(c, dimWin.hx, dimWin.hy, dimWin.hw, dimWin.hh, 14)
            hole(c, dimWin.ix, dimWin.iy, dimWin.iw, dimWin.ih, dimWin.ih / 2)
            c.fill()
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }
    // the island's outline, in your key color
    Rectangle {
        visible: dimWin.sk > 0.02
        property real pulse: 1
        opacity: dimWin.k * dimWin.sk * pulse
        x: dimWin.ix - 4; y: dimWin.iy - 4; width: dimWin.iw + 8; height: dimWin.ih + 8
        radius: M3.sq ? 0 : (height / 2)
        color: "transparent"
        border.width: 3
        border.color: M3.primary
        SequentialAnimation on pulse {
            running: dimWin.spotOn; loops: Animation.Infinite
            NumberAnimation { from: 1; to: 0.45; duration: 1200; easing.type: Easing.InOutSine }
            NumberAnimation { from: 0.45; to: 1; duration: 1200; easing.type: Easing.InOutSine }
        }
    }
}
}
