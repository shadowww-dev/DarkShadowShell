import QtQuick
import QtQuick.Controls as Controls
import Quickshell

Item {
    id: page
    property var ctl
    property string part: ""
    property var route: part ? part.split(".") : []
    property string prefix: part
    property var history: []
    function visitSection() {
        if (!ctl || ctl.page !== 4 || part || !ctl.umbrielSection) return
        const section = ctl.umbrielSection
        ctl.umbrielSection = ""
        history = []
        enter(section.split("."), section)
    }
    Component.onCompleted: visitSection()
    Connections {
        target: page.ctl || null
        function onPageChanged() { page.visitSection() }
    }
    property string query: search.text.toLowerCase().trim()
    property var labels: ({
        layout: "Раскладка окон", appearance: "Внешний вид", input: "Устройства ввода",
        animation: "Анимации", output: "Мониторы", colors: "Цвета", general: "Общие",
        keybinds: "Горячие клавиши", window_rule: "Правила окон", layer_rule: "Правила панелей",
        workspace: "Именованные столы", workspaces: "Рабочие столы", overview: "Обзор",
        hot_corners: "Активные углы", effects: "Эффекты", environment: "Переменные окружения",
        events: "События", global_shortcuts: "Системные сочетания", include: "Подключаемые файлы",
        scratchpad: "Скрытые окна", security_context_rule: "Правила безопасности",
        screencast: "Трансляция экрана", keyboard: "Клавиатура", mouse: "Мышь", touchpad: "Тачпад",
        mode: "Режим", gap: "Отступ", enabled: "Включено", scale: "Масштаб",
        position: "Положение", blur: "Размытие", border: "Рамка", shadow: "Тень",
        action: "Действие", repeat: "Повтор", autostart: "Автозапуск", match: "Условия",
        duration_ms: "Длительность, мс", radius: "Радиус", opacity: "Непрозрачность",
        options: "Параметры", name: "Имя", title: "Заголовок", focus: "Фокус", cursor: "Курсор"
    })
    function label(key) { return labels[key] || String(key).replace(/_/g, " ") }
    function enter(path, name) {
        history = history.concat([{route: route, prefix: prefix}])
        route = path
        prefix = name
        search.text = ""
        list.positionViewAtBeginning()
    }
    function back() {
        const previous = history[history.length - 1]
        history = history.slice(0, -1)
        route = previous ? previous.route : []
        prefix = previous ? previous.prefix : ""
        search.text = ""
        list.positionViewAtBeginning()
    }
    function lookup(path) {
        return path.reduce((value, k) => value == null ? undefined : value[k], Umbriel.draft)
    }
    readonly property var current: lookup(route)
    readonly property var spec: Umbriel.schema.find(x => x.path === prefix) || {}
    readonly property bool arrayGroup: spec.type === "array_of_tables"
    readonly property string wildcard: prefix + ".<name>"
    readonly property var named: Umbriel.schema.find(x => x.path === wildcard)
    function addEntry() {
        const key = newName.text.trim()
        if (!key || !named || Umbriel.countdown) return
        let value = {}
        if (named.type === "float_array") value = [0.25, 0.1, 0.25, 1]
        if (named.type === "string") value = ""
        if (named.type === "string_or_table") value = {action: ""}
        Umbriel.send("add", route.concat([key]), value)
        newName.text = ""
        search.text = key
    }
    function fieldHint(field) {
        if (field.min !== undefined && field.max !== undefined)
            return field.path + "  ·  " + field.min + "…" + field.max
        if (field.format === "action") return "Например, spawn kitty"
        return field.path
    }
    function rows() {
        const result = []
        const base = prefix ? prefix + "." : ""
        if (arrayGroup) {
            for (const [i, item] of (current || []).entries()) {
                const match = item.match || {}
                const title = item.name || match.app_id || match.namespace || match.title || label(prefix)
                result.push({title: (i+1) + " · " + title, path: route.concat([i]), key: prefix + "[]", group:true, remove:true})
            }
        } else if (named) {
            const names = Object.keys(current || {})
            if (prefix === "output") for (const screen of Umbriel.outputs)
                if (!names.includes(screen.name)) names.push(screen.name)
            for (const name of names) {
                const value = (current || {})[name]
                const group = named.type === "table" || named.type === "map" || (value && typeof value === "object" && !Array.isArray(value))
                result.push({title:name, path:route.concat([name]), key:wildcard, group:!!group,
                             value:value, spec:named, remove:value !== undefined, hint:value && value.action || ""})
            }
        } else {
            for (const field of Umbriel.schema) {
                if (!field.path.startsWith(base)) continue
                const key = field.path.slice(base.length)
                if (key.includes(".") || key.includes("[]") || key === "<name>") continue
                const path = route.concat([key])
                const value = lookup(path)
                const group = ["table","map","array_of_tables"].includes(field.type) ||
                              (field.type === "float_or_table" && typeof value === "object")
                result.push({title:label(key), path:path, key:field.path, group:group, spec:field,
                             value:value, remove:value !== undefined && (!group || field.type === "float_or_table"),
                             hint:fieldHint(field)})
            }
        }
        if (!prefix && query) {
            for (const field of Umbriel.schema) {
                if (!field.path.includes(".") || field.path.includes("<") || field.path.includes("[]")) continue
                const path = field.path.split(".")
                const key = path.pop()
                if (field.path.toLowerCase().includes(query) || label(key).toLowerCase().includes(query))
                    result.push({title:label(key), path:path, key:path.join("."), group:true, hint:field.path})
            }
        }
        return result.filter(r => !query || [r.title,r.key,r.hint,typeof r.value === "string" ? r.value : ""].join(" ").toLowerCase().includes(query))
    }
    function display(row) {
        const value = row.value === undefined ? row.spec.default : row.value
        if (value === undefined) return ""
        return typeof value === "string" ? value : JSON.stringify(value)
    }
    function store(row, text) {
        const type = row.spec.type
        let value = text
        try {
            if (["int","float","float_or_table"].includes(type)) {
                value = Number(text)
                if (!text.trim() || !isFinite(value) || (type === "int" && !Number.isInteger(value))) throw Error("Введите число")
            } else if (type.endsWith("_array") && (text.trim().startsWith("[") || !type.includes("_or_"))) {
                value = JSON.parse(text)
                if (!Array.isArray(value)) throw Error("Нужен список в квадратных скобках")
            } else if (["int_or_string","int_or_string_array"].includes(type) && /^\d+$/.test(text)) value = Number(text)
            Umbriel.send("set", row.path, value)
        } catch (error) { Umbriel.error = String(error) }
    }
    function choices(row) {
        if (row.spec.values && row.spec.type === "enum") return row.spec.values
        if (row.spec.format === "output_mode") {
            const output = Umbriel.outputs.find(o => o.name === route[1])
            if (output) return output.modes.map(m => m.width+"x"+m.height+"@"+m.refresh_mhz/1000)
        }
        return []
    }

    Column {
        anchors.fill: parent
        anchors.margins: 14
        anchors.topMargin: 14 + (ctl ? ctl.headOf(ctl.page) : 0)
        spacing: 8
        Row {
            width: parent.width
            spacing: 8
            Btn { visible: page.prefix !== ""; text: "‹"; width: 44; onClicked: page.back() }
            T {
                width: parent.width - actions.width - (page.prefix ? 64 : 12)
                anchors.verticalCenter: parent.verticalCenter
                text: page.route.length ? page.route.map(k => typeof k === "number" ? String(k+1) : page.label(k)).join("  /  ") : "Umbriel " + Umbriel.version
                elide: Text.ElideLeft
                font.pixelSize: 17
                font.weight: Font.DemiBold
            }
            Row {
                id: actions
                spacing: 6
                enabled: !Umbriel.busy
                Btn { visible: Umbriel.backup && !Umbriel.dirty && !Umbriel.countdown; text: "Вернуть"; variant: "text"; onClicked: Umbriel.send("restore") }
                Btn { text: Umbriel.countdown ? "Откатить" : Umbriel.dirty ? "Отменить" : "Обновить"; onClicked: Umbriel.send(Umbriel.countdown ? "revert" : "reload") }
                Btn { visible: Umbriel.dirty || Umbriel.countdown; primary: true; text: Umbriel.countdown ? "Оставить · " + Umbriel.countdown : "Применить"; onClicked: Umbriel.send(Umbriel.countdown ? "keep" : "apply") }
            }
        }
        T {
            id: status
            width: parent.width
            text: Umbriel.error || Umbriel.status || (Umbriel.dirty ? "Изменения ожидают применения" :
                  page.prefix === "general" ? "Автозапуск сработает при следующем входе." :
                  page.prefix === "output.<name>" ? "Подтвердите новый режим экрана в течение 20 секунд." : "")
            visible: text.length > 0
            wrapMode: Text.WrapAnywhere
            maximumLineCount: 4
            elide: Text.ElideRight
            color: Umbriel.error ? M3.error : M3.primary
            font.pixelSize: 13
        }
        Row {
            id: tools
            enabled: !Umbriel.countdown
            width: parent.width
            spacing: 6
            Field { id: search; placeholder: "Поиск в разделе"; width: parent.width - (add.visible ? add.width + 6 : 0) - (newName.visible ? newName.width + 6 : 0) }
            Field { id: newName; visible: !!page.named; width: parent.width * 0.32; placeholder: page.prefix === "keybinds" ? "Mod+Shift+K" : "Имя"; onAccepted: page.addEntry() }
            Btn { id: add; visible: !!page.named || page.arrayGroup; text: "+ Добавить"; onClicked: page.arrayGroup ? Umbriel.send("append", page.route) : page.addEntry() }
        }
        Flow {
            id: screenTools
            width: parent.width
            visible: page.prefix === "output.<name>"
            spacing: 5
            function change(key, value) {
                Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-screens", key, value])
                Umbriel.status = "Настройки панели и виджетов сохранены"
            }
            Btn { text: "Основной экран"; onClicked: screenTools.change("main", page.route[1]) }
            Btn { text: "Виджеты сюда"; onClicked: screenTools.change("widgets", page.route[1]) }
            Btn { text: "Панель на всех"; onClicked: screenTools.change("bar-all", "on") }
            Btn { text: "Только на основном"; onClicked: screenTools.change("bar-all", "off") }
        }
        ListView {
            id: list
            width: parent.width
            height: Math.max(0, parent.height - actions.height - tools.height - 16 - (status.visible ? status.height + 8 : 0) - (screenTools.visible ? screenTools.height + 8 : 0))
            clip: true
            spacing: 5
            property real previousY: 0
            Connections {
                target: Umbriel
                function onBusyChanged() { if (Umbriel.busy) list.previousY = list.contentY }
                function onDraftChanged() {
                    Qt.callLater(function() {
                        list.contentY = Math.max(0, Math.min(list.previousY, list.contentHeight - list.height))
                    })
                }
            }
            model: page.rows()
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: Controls.ScrollBar {}
            delegate: Rectangle {
                id: card
                required property var modelData
                readonly property var row: modelData
                width: list.width - 12
                height: 66
                radius: 14
                color: M3.surfaceHigh
                Column {
                    x: 14
                    width: Math.max(0, controls.x - 26)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    T { width: parent.width; text: card.row.title; elide: Text.ElideRight; font.weight: Font.Medium }
                    T {
                        width: parent.width
                        text: card.row.hint || card.row.key
                        color: M3.inkDim
                        elide: Text.ElideLeft
                        font.pixelSize: 11
                    }
                }
                MouseArea {
                    enabled: card.row.group
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: page.enter(card.row.path, card.row.key)
                }
                Row {
                    id: controls
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5
                    enabled: !Umbriel.busy && !Umbriel.countdown
                    Loader {
                        property var itemRow: card.row
                        sourceComponent: card.row.group ? arrow : card.row.spec.type === "bool" ? toggle :
                                         page.choices(card.row).length ? dropdown : entry
                    }
                    Btn {
                        visible: !!card.row.remove
                        width: 42
                        text: card.row.group || page.named ? "×" : "↺"
                        variant: "text"
                        onClicked: Umbriel.send("remove", card.row.path)
                    }
                }
            }
        }
    }
    Controls.Popup {
        id: arrayEditor
        property var field
        property var items: []
        anchors.centerIn: parent
        width: Math.min(page.width - 24, 680)
        height: Math.min(page.height - 24, 480)
        modal: true
        background: Rectangle { radius: 20; color: M3.surfaceHigh }
        Column {
            anchors.fill: parent
            spacing: 10
            T { text: arrayEditor.field ? arrayEditor.field.title : ""; font.pixelSize: 18 }
            ListView {
                id: arrayList
                width: parent.width
                height: parent.height - 100
                clip: true
                spacing: 6
                model: arrayEditor.items
                delegate: Row {
                    id: arrayRow
                    required property int index
                    required property var modelData
                    spacing: 6
                    Field {
                        width: arrayList.width - 60
                        text: String(arrayRow.modelData)
                        onTextChanged: if (arrayRow.index >= 0 && arrayRow.index < arrayEditor.items.length)
                            arrayEditor.items[arrayRow.index] = text
                    }
                    Btn {
                        width: 44
                        text: "×"
                        onClicked: arrayEditor.items = arrayEditor.items.filter((v, i) => i !== arrayRow.index)
                    }
                }
            }
            Row {
                spacing: 6
                Btn { text: "+ Строка"; onClicked: { arrayEditor.items = arrayEditor.items.concat([""]); arrayList.positionViewAtEnd() } }
                Btn { text: "Отмена"; onClicked: arrayEditor.close() }
                Btn {
                    text: "Готово"
                    primary: true
                    onClicked: {
                        const field = arrayEditor.field
                        const numeric = ["int_array","float_array"].includes(field.spec.type)
                        const values = numeric ? arrayEditor.items.map(Number) : arrayEditor.items.slice()
                        if (numeric && values.some(v => !isFinite(v))) { Umbriel.error = "Введите числа"; return }
                        Umbriel.send("set", field.path, values)
                        arrayEditor.close()
                    }
                }
            }
        }
    }
    Component { id: arrow; Btn { width: 44; text: "›"; onClicked: page.enter(itemRow.path, itemRow.key) } }
    Component {
        id: toggle
        Controls.Switch {
            checked: page.display(itemRow) === "true"
            onClicked: Umbriel.send("set", itemRow.path, checked)
        }
    }
    Component {
        id: dropdown
        Controls.ComboBox {
            width: Math.min(256, page.width * 0.37)
            model: page.choices(itemRow)
            currentIndex: model.indexOf(page.display(itemRow))
            editable: itemRow.spec.format === "output_mode"
            onAccepted: page.store(itemRow, editText)
            displayText: page.display(itemRow) || "По умолчанию"
            onActivated: index => Umbriel.send("set", itemRow.path, model[index])
        }
    }
    Component {
        id: entry
        Row {
            spacing: 4
            Btn {
                visible: itemRow.spec.type.endsWith("_array")
                text: "Список"
                width: 88
                onClicked: {
                    arrayEditor.field = itemRow
                    const value = itemRow.value === undefined ? itemRow.spec.default : itemRow.value
                    arrayEditor.items = Array.isArray(value) ? value.slice() : value === undefined ? [] : [value]
                    arrayEditor.open()
                }
            }
            Field {
                id: input
                width: Math.min(300, page.width * 0.35)
                text: page.display(itemRow)
                placeholder: itemRow.spec.format || itemRow.spec.type
                onAccepted: page.store(itemRow, text)
            }
            Btn { width: 42; text: "✓"; onClicked: page.store(itemRow, input.text) }
            Btn {
                visible: itemRow.spec.type === "float_or_table" ||
                         (itemRow.spec.type === "string_or_table" && itemRow.value !== undefined)
                width: 42
                text: "…"
                onClicked: {
                    if (itemRow.value === undefined)
                        Umbriel.send("set", itemRow.path, {horizontal:1.0, vertical:1.0})
                    else Umbriel.send("expand", itemRow.path)
                }
            }
        }
    }
}
