pragma Singleton
import QtQuick

// The Material symbol that goes with some English words: a section's name (SectionTitle.qml), a line of what is new, a message.
// The first rule that fits wins; "" when none does.
QtObject {
    readonly property var map: [
        [/^now$/, "sync"], [/^new in|new in v/, "new_releases"], [/^more$/, "more_horiz"], [/^workspaces/, "workspaces"], [/^where$/, "layers"], [/type scale/, "format_size"],
        [/at rest/, "schedule"], [/grows into/, "open_in_full"], [/^the card/, "web_asset"], [/minimal/, "crop_square"], [/fastfetch|^shell$|terminal/, "terminal"],
        [/try it/, "play_circle"], [/easing|curve/, "timeline"], [/duration/, "timer"], [/swaync/, "notifications"], [/video/, "videocam"], [/^size$|scale/, "aspect_ratio"],
        [/refresh/, "autorenew"], [/when to/, "event_available"], [/^dynamic$/, "auto_awesome"], [/monochrome/, "contrast"], [/while you play/, "sports_esports"], [/lock screen/, "lock"],
        [/lookup/, "travel_explore"], [/button/, "smart_button"], [/visuali/, "graphic_eq"], [/^background/, "image"], [/task view/, "view_carousel"], [/^modules/, "view_column"],
        [/^share/, "share"], [/gallery|communit/, "photo_library"], [/report|problem|bug/, "bug_report"], [/what.s new/, "new_releases"],
        [/password|passkey/, "password"], [/account|users\b/, "group"], [/\buser|you\b|profile/, "person"],
        [/\bdock/, "dock_to_bottom"], [/notif|pop-?up/, "notifications"], [/sound|sfx|volume|audio/, "volume_up"],
        [/wallpaper/, "wallpaper"], [/colou?r|palette|theme|tint/, "palette"], [/\bfont|text\b|typeface/, "text_fields"],
        [/shape|corner/, "interests"], [/motion|anim|spring|bounce/, "animation"], [/window|tile|float/, "select_window"],
        [/keybind|shortcut|\bkeys?\b|keyboard/, "keyboard"], [/language|region|translat/, "translate"],
        [/monitor|screen|display|resolution/, "monitor"], [/\bidle|sleep|suspend/, "bedtime"], [/\block/, "lock"],
        [/world clock/, "public"], [/countdown/, "hourglass_top"], [/photo/, "image"], [/fine controls|glass/, "blur_on"], [/clock|time|date/, "schedule"], [/weather/, "partly_cloudy_day"], [/music|media|player|song/, "music_note"],
        [/gam(e|ing)/, "sports_esports"], [/perform|light mode|speed|lighter/, "speed"], [/update|version/, "system_update"],
        [/secur|scan|virus|harden/, "shield"], [/privacy|hidden|hide/, "visibility_off"], [/record|capture/, "videocam"],
        [/launcher|search|rofi/, "search"], [/island/, "pill"], [/widget/, "widgets"], [/cursor|pointer|mouse/, "mouse"],
        [/file|folder/, "folder"], [/wi-?fi|network|internet/, "wifi"], [/bluetooth/, "bluetooth"],
        [/battery|power|energy/, "battery_full"], [/start|autostart|login/, "rocket_launch"], [/hyprland|niri|compositor/, "tune"],
        [/about|credit|thank/, "info"], [/reset|danger|remove/, "restart_alt"], [/layout|position|place/, "dashboard"],
        [/icon|app/, "apps"], [/blur|transparen|see-through|opacity/, "blur_on"], [/gap|border/, "border_style"],
        [/tool/, "build"], [/bar\b|panel/, "toolbar"], [/style|look|appearance/, "brush"],
        [/computer|system|hardware|machine/, "computer"], [/made with|open source|project|code/, "code"], [/download|get more|install/, "download"]
    ]
    function of(text) {
        const e = String(text).toLowerCase()
        for (let i = 0; i < map.length; i++) if (map[i][0].test(e)) return map[i][1]
        return ""
    }
    // a message at the bottom of the window (Toast.qml)
    function message(text) {
        const e = String(text).toLowerCase()
        if (/up to date|updated/.test(e)) return "verified"
        if (/available/.test(e)) return "system_update_alt"
        if (/could not|did not|failed|error|not found|no such|cannot/.test(e)) return "error"
        if (/download/.test(e)) return "download"
        if (/reload|reset/.test(e)) return "restart_alt"
        if (/^applied|saved/.test(e)) return "check"
        return of(e) || "check"
    }
}
