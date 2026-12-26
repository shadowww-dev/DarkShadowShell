import Quickshell
import Quickshell.Io
import QtQuick

// Settings > Desktop > Infinite Desktop (V8.70): the windows of a workspace on an endless canvas that you move and zoom.
// It is Sarods2D's hyprland-infinite-canvas; rice-canvas gets it, builds it and turns it on and off.
Item {
    id: page
    property var ctl: Prefs.win
    property var st: ({ version: "", why: "", installed: false, on: false, group: false, groupNow: false, ok: false, busy: false, health: { daemon: false, reads: false, plugins: [], zoom: false }, live: { state: "", steps: [] }, settings: {} })
    property bool known: false
    property bool starting: false
    readonly property var lv: st.live || ({ state: "", steps: [] })
    readonly property bool running: starting || lv.state === "running"
    readonly property bool broken: st.installed && st.on && !st.ok && !running
    readonly property bool niri: !!Quickshell.env("NIRI_SOCKET")
    readonly property bool can: known && st.why === ""

    Process {
        id: stP
        command: [Quickshell.env("HOME") + "/.local/bin/rice-canvas", "state"]
        running: page.visible
        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); page.st = j; page.known = true; if (j.live && j.live.state !== "") page.starting = false } catch (e) { } } }
    }
    Timer { interval: page.running ? 700 : 5000; repeat: true; running: page.visible; onTriggered: if (!stP.running) stP.running = true }
    Timer { id: soon; interval: 500; onTriggered: stP.running = true }
    Timer { id: giveUp; interval: 6000; onTriggered: page.starting = false }
    onVisibleChanged: if (visible) stP.running = true
    function sh(args) { Quickshell.execDetached(["setsid", "-f", Quickshell.env("HOME") + "/.local/bin/rice-canvas"].concat(args)); soon.restart() }
    function install() {
        page.starting = true; giveUp.restart()
        page.sh(["install"])
        if (page.ctl) page.ctl.status = I18n.t("A password window opens once: packages and the input group")
    }
    function begin(what) { page.starting = true; giveUp.restart(); page.sh([what]) }
    function put(sec, key, v) {
        const n = JSON.parse(JSON.stringify(page.st)); n.settings[sec][key] = v; page.st = n
        page.sh(["set", sec, key, JSON.stringify(v)])
        if (page.ctl) page.ctl.status = I18n.t("Applied")
    }
    // only what this version of it really has
    function has(sec, key) { const s = page.st.settings || {}; return s[sec] !== undefined && typeof s[sec][key] === "boolean" }
    readonly property var parts: [
        { s: "canvaszoom", k: "enabled", n: I18n.t("Zoom"), d: I18n.t("SUPER + wheel zooms at the pointer; every workspace keeps its own zoom"), i: "zoom_in" },
        { s: "magnet", k: "enabled", n: I18n.t("Magnets"), d: I18n.t("A window you drag snaps to the edges of the others"), i: "attractions" },
        { s: "livedrag", k: "enabled", n: I18n.t("Windows make room"), d: I18n.t("Tiled windows move aside while you drag one"), i: "move_selection_right" },
        { s: "drawterm", k: "enabled", n: I18n.t("Draw a terminal"), d: I18n.t("SUPER + drag on the empty desktop: a terminal opens in the rectangle"), i: "ink_selection" },
        { s: "touchcanvas", k: "enabled", n: I18n.t("Touchpad"), d: I18n.t("SUPER + ALT and two fingers: move the canvas, pinch to zoom"), i: "pinch" },
        { s: "doubleborder", k: "enabled", n: I18n.t("Second border"), d: I18n.t("One more line around the border of a window"), i: "select_window" },
        { s: "general", k: "all_floating", n: I18n.t("Every workspace is a canvas"), d: I18n.t("New windows float. Off: you turn it on for a workspace with SUPER + D"), i: "all_out" }
    ].filter(function(p) { return page.has(p.s, p.k) })
    readonly property var keys: [
        ["SUPER + D", I18n.t("this workspace: canvas or tiles")], ["SUPER + ALT + " + I18n.t("mouse"), I18n.t("move the canvas")],
        ["SUPER + " + I18n.t("wheel"), I18n.t("zoom in and out")], ["SUPER + " + I18n.t("arrows"), I18n.t("go to the next window that way")],
        ["SUPER + SHIFT + " + I18n.t("arrows"), I18n.t("move the window")], ["SUPER + CTRL + " + I18n.t("arrows"), I18n.t("make it bigger or smaller")],
        ["SUPER + Space, C", I18n.t("back to 100 %")]
    ]

    PageScroll {
        anchors.fill: parent

        // ---------- hero: a small canvas that drifts and zooms ----------
        Rectangle {
            width: parent.width; height: Math.max(200, hc.implicitHeight + 48); radius: M3.sq ? 0 : (M3.rXL); clip: true
            gradient: Gradient { GradientStop { position: 0; color: M3.stageTop } GradientStop { position: 1; color: M3.stageBottom } }
            Item {
                id: cv
                anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                width: Math.min(340, parent.width * 0.42); clip: true
                // where the view is, and how far away: it stops by one window, then goes on to the next
                property real vx: 0
                property real vy: 0
                property real far: 0.62
                readonly property var stops: [[0, 0, 1], [150, 60, 0.62], [230, 90, 1], [40, 150, 0.5], [0, 0, 1]]
                property int at: 0
                Timer { interval: 2600; repeat: true; running: page.visible; triggeredOnStart: true; onTriggered: { cv.at = (cv.at + 1) % cv.stops.length; const s = cv.stops[cv.at]; cv.vx = s[0]; cv.vy = s[1]; cv.far = s[2] } }
                Behavior on vx { NumberAnimation { duration: M3.d(1500); easing.type: Easing.InOutCubic } }
                Behavior on vy { NumberAnimation { duration: M3.d(1500); easing.type: Easing.InOutCubic } }
                Behavior on far { NumberAnimation { duration: M3.d(1500); easing.type: Easing.InOutCubic } }
                Repeater {
                    model: [[-70, -44, 140, 88, "terminal"], [170, 50, 120, 84, "folder"], [90, -84, 96, 60, "music_note"], [-20, 104, 110, 90, "image"], [130, 170, 150, 80, "public"], [-190, 30, 100, 110, "chat"], [310, -40, 110, 70, "description"]]
                    Rectangle {
                        required property var modelData
                        required property int index
                        readonly property bool hot: index === 0
                        opacity: Math.max(0, Math.min(1, x / 46))          // they fade out before the text
                        x: cv.width / 2 + (modelData[0] - cv.vx) * cv.far; y: cv.height / 2 + (modelData[1] - cv.vy) * cv.far
                        width: modelData[2] * cv.far; height: modelData[3] * cv.far; radius: M3.sq ? 0 : 14 * cv.far
                        color: hot ? M3.primaryContainer : M3.surfaceHigh; border.width: 2; border.color: hot ? M3.primary : M3.outlineVariant
                        Icon { anchors.centerIn: parent; name: modelData[4]; glyph: ""; size: 26; scale: cv.far; color: parent.hot ? M3.inkPrimaryC : M3.inkDim }
                    }
                }
            }
            Column {
                id: hc
                x: 26; anchors.verticalCenter: parent.verticalCenter; width: parent.width - cv.width - 44; spacing: 10
                T { kind: "title"; text: I18n.t("Infinite Desktop"); font.pixelSize: 26; font.weight: Font.Medium }
                T { kind: "reading"; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.inkDim
                    text: !page.known ? "" : page.niri ? I18n.t("Hyprland only. niri has an endless strip of windows of its own.")
                        : page.st.why === "version" ? I18n.t("It needs Hyprland 0.57 and you have %1. Its plugins fit one version only.", page.st.version)
                        : page.st.why === "nixos" ? I18n.t("On NixOS, Hyprland plugins come from your configuration, so this page cannot install it.")
                        : page.st.why === "hyprland" ? I18n.t("Hyprland does not answer.")
                        : page.st.installed ? (page.running ? I18n.t("Starting it…") : page.st.on ? (page.st.ok ? I18n.t("It runs. Hold SUPER + ALT and move the mouse; SUPER + wheel zooms.") : I18n.t("It is on, but a part of it does not run. Fix starts what is missing.")) : I18n.t("It is installed and off."))
                        : I18n.t("Your windows on an endless canvas: move it, zoom out to see them all, and go back in where you want.") }
                Flow {
                    width: parent.width; spacing: 10; visible: page.can && !page.niri
                    Btn { visible: !page.st.installed; opacity: page.running ? 0.6 : 1; enabled: !page.running; primary: true; sym: "download"; text: page.running ? I18n.t("Installing…") : (page.lv.state === "failed" ? I18n.t("Try again") : I18n.t("Install")); onClicked: page.install() }
                    Btn { visible: page.st.installed && !page.running; primary: !page.st.on; sym: "power_settings_new"; text: page.st.on ? I18n.t("Turn off") : I18n.t("Turn on"); onClicked: page.st.on ? page.sh(["off"]) : page.begin("on") }
                    Btn { visible: page.broken; primary: true; sym: "build"; text: I18n.t("Fix"); onClicked: page.begin("start") }
                    Btn { visible: page.st.installed && !page.running; variant: "text"; sym: "content_copy"; text: I18n.t("Copy report"); onClicked: {
                        Quickshell.execDetached(["sh", "-c", '"$HOME/.local/bin/rice-canvas" check 2>&1 | wl-copy'])
                        if (page.ctl) page.ctl.status = I18n.t("Copied. Paste it where you ask for help") } }
                }
            }
        }

        // ---------- what the install does ----------
        Rectangle {
            visible: page.running || page.lv.state === "failed"
            width: parent.width; height: stl.implicitHeight + 28; radius: M3.sq ? 0 : (M3.rL); color: M3.surfaceC
            Column {
                id: stl
                x: 18; y: 14; width: parent.width - 36; spacing: 2
                Repeater {
                    model: page.lv.steps || []
                    Item {
                        required property var modelData
                        width: stl.width; height: Math.max(34, sc.implicitHeight + 10)
                        Icon { id: si; y: 7; name: modelData.k === "ok" ? "check_circle" : (modelData.k === "fail" ? "error" : "progress_activity"); glyph: ""; size: 20; color: modelData.k === "fail" ? M3.error : M3.primary
                            RotationAnimation on rotation { running: modelData.k === "run" && page.visible; from: 0; to: 360; duration: 900; loops: Animation.Infinite; onRunningChanged: if (!running) si.rotation = 0 } }
                        Column { id: sc; x: 34; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 34
                            T { width: parent.width; elide: Text.ElideRight; text: I18n.t(modelData.t); font.pixelSize: 14; font.weight: Font.Medium }
                            T { visible: !!modelData.d; kind: "reading"; width: parent.width; wrapMode: Text.WordWrap; text: modelData.d ? I18n.t(modelData.d) : ""; font.pixelSize: 12; color: modelData.k === "fail" ? M3.error : M3.inkDim } }
                    }
                }
            }
        }

        // ---------- before you install ----------
        Column {
            visible: page.can && !page.niri && page.known && !page.st.installed && !page.running
            width: parent.width; spacing: 10
            SectionTitle { text: I18n.t("Before you install") }
            SettingRow { sym: "group_add"; label: I18n.t("You join the input group"); desc: I18n.t("It reads the mouse and the keys itself. Every program you run can do that then") }
            SettingRow { sym: "build"; label: I18n.t("It is built on this computer"); desc: I18n.t("A minute or two, and by itself again after a Hyprland update") }
            SettingRow { sym: "keyboard"; label: I18n.t("A few keys change"); desc: I18n.t("SUPER + D, SUPER + arrows and SUPER + wheel belong to the canvas while it is on") }
        }

        // ---------- what of it runs ----------
        Column {
            visible: page.broken
            width: parent.width; spacing: 10
            SectionTitle { text: I18n.t("What runs") }
            SettingRow { sym: page.st.group ? "check_circle" : "error"; label: I18n.t("The input group"); desc: page.st.group ? I18n.t("You are in it") : I18n.t("You are not in it, so it cannot read the mouse") }
            SettingRow { sym: page.st.health.zoom ? "check_circle" : "error"; label: I18n.t("Plugins in Hyprland"); desc: page.st.health.plugins.length ? page.st.health.plugins.join(", ") : I18n.t("None is loaded") }
            SettingRow { sym: page.st.health.reads ? "check_circle" : "error"; label: I18n.t("The part that reads the mouse"); desc: page.st.health.reads ? I18n.t("Runs") : page.st.health.daemon ? I18n.t("Runs, but may not read the mouse") : I18n.t("Does not run") }
        }

        // ---------- its parts ----------
        Column {
            visible: page.st.installed && page.st.on && page.parts.length > 0
            width: parent.width; spacing: 10
            SectionTitle { text: I18n.t("Parts") }
            Repeater {
                model: page.parts.length
                ToggleRow {
                    required property int index
                    readonly property var p: page.parts[index] || ({ s: "", k: "", n: "", d: "", i: "" })
                    sym: p.i; label: p.n; desc: p.d; lit: checked
                    checked: p.s !== "" && page.st.settings[p.s] !== undefined && page.st.settings[p.s][p.k] === true
                    onToggled: function(v) { page.put(p.s, p.k, v) }
                }
            }
        }

        // ---------- keys ----------
        Column {
            visible: page.can && !page.niri
            width: parent.width; spacing: 10
            SectionTitle { text: I18n.t("Keys") }
            Rectangle {
                width: parent.width; height: kl.implicitHeight + 28; radius: M3.sq ? 0 : (M3.rL); color: M3.surfaceC
                Grid {
                    id: kl
                    x: 18; y: 14; width: parent.width - 36; columns: width > 620 ? 2 : 1; columnSpacing: 20; rowSpacing: 6
                    Repeater {
                        model: page.keys
                        Item {
                            required property var modelData
                            width: (kl.width - (kl.columns - 1) * 20) / kl.columns; height: 36
                            Rectangle { id: kc; anchors.verticalCenter: parent.verticalCenter; width: kt.implicitWidth + 22; height: 28; radius: M3.sq ? 0 : 10; color: M3.surfaceHighest
                                T { id: kt; anchors.centerIn: parent; text: modelData[0]; font.pixelSize: 12; font.weight: Font.DemiBold } }
                            T { x: kc.width + 12; width: parent.width - x; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: modelData[1]; font.pixelSize: 13; color: M3.inkDim }
                        }
                    }
                }
            }
        }

        // ---------- whose it is ----------
        SettingRow {
            visible: page.known
            sym: "favorite"; label: I18n.t("Made by Sarods2D"); desc: "hyprland-infinite-canvas"
            reserved: 300
            Row {
                anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Btn { visible: page.st.installed && !page.running; variant: "text"; text: I18n.t("Remove"); onClicked: page.sh(["remove"]) }
                Btn { sym: "open_in_new"; text: I18n.t("See it"); onClicked: Quickshell.execDetached(["xdg-open", "https://codeberg.org/sarodscommits/hyprland-infinite-canvas"]) }
            }
        }
    }
}
