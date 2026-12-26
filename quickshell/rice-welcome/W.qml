pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The words and the color of the welcome tour: W.t("English text") in the language of the shell (lang/<code>.json;
// English when there is no translation), and the key color of your wallpaper, which changes while you pick a look.
Singleton {
    id: w
    readonly property string home: Quickshell.env("HOME")
    property string lang: "en"
    property var table: ({})
    function t(s) { const v = table[s]; return v !== undefined ? v : s }
    // no language chosen yet: the one of the system, when we have it
    readonly property var langs: [["en", "English"], ["pl", "Polski"], ["de", "Deutsch"], ["es", "Español"], ["fr", "Français"], ["it", "Italiano"],
        ["pt-BR", "Português"], ["nl", "Nederlands"], ["cs", "Čeština"], ["sv", "Svenska"], ["ro", "Română"], ["hu", "Magyar"], ["tr", "Türkçe"],
        ["ru", "Русский"], ["uk", "Українська"], ["ja", "日本語"], ["ko", "한국어"], ["zh-CN", "简体中文"], ["id", "Indonesia"], ["vi", "Tiếng Việt"]]
    function system() {
        const s = Qt.locale().name.replace("_", "-")
        for (const l of langs) if (l[0] === s || l[0] === s.split("-")[0] || l[0].split("-")[0] === s.split("-")[0]) return l[0]
        return "en"
    }
    function pick(code) { lang = code; save("lang", code); if (["ja", "ko", "zh-CN"].indexOf(code) >= 0) Quickshell.execDetached([home + "/.local/bin/rice-fonts", "cjk", code]) }
    function save(key, value) {
        Quickshell.execDetached(["python3", "-c",
            "import fcntl,json,os,sys\np=os.path.expanduser('~/.config/rice/settings-app.json')\n" +
            "os.makedirs(os.path.dirname(p),exist_ok=True)\nl=open(p+'.lock','w');fcntl.flock(l,fcntl.LOCK_EX)\n" +
            "try: d=json.load(open(p))\nexcept Exception: d={}\nd[sys.argv[1]]=json.loads(sys.argv[2])\n" +
            "json.dump(d,open(p+'.tmp','w'))\nos.replace(p+'.tmp',p)", key, JSON.stringify(value)])
    }
    FileView {
        path: w.home + "/.config/rice/settings-app.json"; printErrors: false; blockLoading: true
        onLoaded: { let l = ""; try { l = JSON.parse(text()).lang || "" } catch (e) { } w.lang = l !== "" ? l : w.system() }
        onLoadFailed: w.lang = w.system()
    }
    FileView {
        path: /^[a-zA-Z-]{2,6}$/.test(w.lang) && w.lang !== "en" ? Quickshell.shellDir + "/lang/" + w.lang + ".json" : ""; printErrors: false
        onLoaded: { try { w.table = JSON.parse(text()) } catch (e) { w.table = ({}) } }
        onLoadFailed: w.table = ({})
    }
    onLangChanged: if (lang === "en") table = ({})

    // the key color, made light enough for the night
    property color seed: "#8fb4ff"
    Behavior on seed { ColorAnimation { duration: 700; easing.type: Easing.InOutCubic } }
    readonly property real hue: seed.hslHue < 0 ? 0.6 : seed.hslHue
    readonly property real sat: seed.hslHue < 0 || seed.hslSaturation < 0.08 ? 0 : Math.max(0.4, Math.min(0.85, seed.hslSaturation))
    readonly property color key: Qt.hsla(hue, sat, 0.8, 1)
    readonly property color inkKey: Qt.hsla(hue, Math.min(sat, 0.5), 0.12, 1)
    readonly property color container: Qt.hsla(hue, sat * 0.4, 0.23, 1)
    readonly property color panel: Qt.hsla(hue, sat * 0.18, 0.075, 0.94)
    readonly property color card: Qt.hsla(hue, sat * 0.2, 0.135, 1)
    readonly property color cardHi: Qt.hsla(hue, sat * 0.22, 0.185, 1)
    readonly property color dim: Qt.hsla(hue, sat * 0.2, 0.7, 1)
    FileView {
        id: css
        path: w.home + "/.config/rice/colors.css"; printErrors: false; watchChanges: true; onFileChanged: reload()
        onLoaded: { const r = /@define-color accent *(#[0-9a-fA-F]{6})/.exec(text()); if (r) w.seed = r[1] }
    }
}
