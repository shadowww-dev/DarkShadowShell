pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: editor
    property var schema: []
    property var draft: ({})
    property var outputs: []
    property string version: ""
    property bool dirty: false
    property bool backup: false
    property bool busy: false
    property string error: ""
    property string status: ""
    property int countdown: 0

    function send(op, path, value) {
        if (busy || !helper.running) return
        busy = true
        error = ""
        status = ""
        helper.write(JSON.stringify({op, path, value}) + "\n")
    }

    Process {
        id: helper
        command: [Quickshell.env("HOME") + "/.local/bin/rice-umbriel-settings"]
        stdinEnabled: true
        running: Wmk.umbriel
        stdout: SplitParser {
            onRead: function(line) {
                editor.busy = false
                try {
                    const reply = JSON.parse(line)
                    editor.error = reply.error || ""
                    if (reply.error) return
                    if (reply.schema) {
                        editor.schema = reply.schema
                        editor.outputs = reply.outputs
                        editor.version = reply.version
                    }
                    editor.draft = reply.data
                    editor.dirty = !!reply.dirty
                    editor.backup = reply.backup
                    editor.countdown = reply.preview ? 20 : 0
                    editor.status = reply.op === "apply" ? "Сохранено" :
                                    reply.op === "restore" ? "Загружена предыдущая версия. Нажмите «Применить»." : ""
                } catch (e) { editor.error = String(e) }
            }
        }
        onExited: {
            editor.busy = false
            if (!editor.error) editor.error = "Редактор остановлен. Перезапустите настройки."
        }
    }
    Timer {
        interval: 1000
        repeat: true
        running: editor.countdown > 0
        onTriggered: if (--editor.countdown === 0) editor.send("reload")
    }
}
