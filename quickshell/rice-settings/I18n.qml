pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The language of Settings (Settings > System > Languages). I18n.t("English text") gives the text in the chosen
// language, or the English text when there is no translation yet. The words are in
// lang/<code>.json, and only the language you use is read (all twenty sat in memory before).
Singleton {
    id: i18n
    // "en" or one of the codes below
    readonly property string lang: Prefs.lang
    property var table: ({})
    // read at once (not a moment later), so no page is ever drawn in English first
    property FileView file: FileView {
        path: i18n.lang === "en" || !/^[a-zA-Z-]{2,6}$/.test(i18n.lang) ? "" : Quickshell.shellDir + "/lang/" + i18n.lang + ".json"
        blockLoading: true
        printErrors: false
        onPathChanged: i18n.read()
    }
    Component.onCompleted: read()
    function read() {
        let t = {}
        if (file.path !== "") { try { t = JSON.parse(file.text()) } catch (e) { t = {} } }
        table = t
    }
    readonly property int count: Object.keys(table).length
    // dates in the chosen language
    readonly property var loc: Qt.locale(lang === "en" ? "en_US" : lang.replace("-", "_"))

    // [code, name in its own language, name in English]
    readonly property var langs: [
        ["en", "English", "English"], ["pl", "Polski", "Polish"], ["pt-BR", "Português (Brasil)", "Portuguese (Brazil)"],
        ["es", "Español", "Spanish"], ["fr", "Français", "French"], ["de", "Deutsch", "German"],
        ["it", "Italiano", "Italian"], ["nl", "Nederlands", "Dutch"], ["ru", "Русский", "Russian"],
        ["uk", "Українська", "Ukrainian"], ["tr", "Türkçe", "Turkish"], ["cs", "Čeština", "Czech"],
        ["sv", "Svenska", "Swedish"], ["ro", "Română", "Romanian"], ["hu", "Magyar", "Hungarian"],
        ["ja", "日本語", "Japanese"], ["ko", "한국어", "Korean"], ["zh-CN", "简体中文", "Chinese (Simplified)"],
        ["id", "Bahasa Indonesia", "Indonesian"], ["vi", "Tiếng Việt", "Vietnamese"]
    ]
    function nameOf(code) {
        for (let k = 0; k < langs.length; k++) if (langs[k][0] === code) return langs[k][1]
        return "English"
    }
    // the English text of a translated one (section icons pick their symbol from the English words)
    readonly property var back: { const r = {}; const k = Object.keys(table); for (let i = 0; i < k.length; i++) r[table[k[i]]] = k[i]; return r }
    function en(s) { return lang === "en" ? s : (back[s] !== undefined ? back[s] : s) }
    // the weather in words, as wttr.in writes it ("Partly Cloudy " and "Partly cloudy" are one)
    function wx(s) { const c = (s || "").trim(); return c === "" ? "" : t(c.charAt(0).toUpperCase() + c.slice(1).toLowerCase()) }
    // text in the chosen language; "%1" in the text is replaced by a
    function t(s, a, b) {
        const v = table[s]
        let r = v !== undefined ? v : s
        if (a !== undefined) r = r.replace("%1", a)
        if (b !== undefined) r = r.replace("%2", b)
        return r
    }
}
