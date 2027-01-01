import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../components"

// Сторінка налаштувань, побудована з опису (schema) — як розділи «Параметрів системи» KDE.
// schema: [ { title, icon, items: [ { type, key, label, hint, ... } ] } ]
//   type "toggle"  — перемикач
//   type "slider"  — from, to, step, suffix, decimals, mul (значення в налаштуваннях = повзунок * mul),
//                    zeroText ("ніколи" тощо — підпис для 0)
//   type "choice"  — options: [ { v, t } ]
//   type "text"    — рядок, застосовується Enter-ом
//   type "button"  — cmd (shell), text
// Значення читаються/пишуться через bin/usettings (переживають перезапуск).
Item {
    property alias flow: col
    id: page

    property var schema: []
    property var vals: Vals.v          // останні відомі значення — сторінка заповнена одразу, свіжі підтягуються
    property string find: ""
    readonly property string ctl: Quickshell.env("HOME") + "/.config/quickshell-settings/bin/usettings"
    property string note: ""

    function val(k, d) { const x = vals[k]; return (x === undefined || x === null) ? d : x }
    // «needs»: розділ / рядок показується лише якщо таке залізо є (hw.battery, hw.lid, hw.touchpad, hw.kbdlight, hw.dgpu…)
    // «when»: [ключ, значення] — рядок має сенс лише в цьому режимі (колір — у режимі «колір»)
    function has(o) { return !o || ((!o.needs || page.val(o.needs, true) !== false) && (!o.when || String(page.val(o.when[0], "")) === o.when[1])) }

    // знайдене через пошук: прокрутити до рядка й підсвітити
    property var hitRow: null
    onFindChanged: findT.restart()
    Timer { id: findT; interval: 160; running: page.find !== ""; property int tries: 0
        onTriggered: {
            page.hitRow = null
            if (page.find === "") return
            const walk = o => { if (o.isRow && o.it.label === page.find) return o; for (const c of o.children) { const r = walk(c); if (r) return r } return null }
            const r = walk(col)
            if (!r) { if (++tries < 8) restart(); return }
            tries = 0
            page.hitRow = r
            aim(); aimT.left = 8; aimT.restart()
            hitOff.restart()
        } }
    function aim() { if (hitRow) flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, hitRow.mapToItem(col, 0, 0).y - flick.height / 3)) }
    Timer { id: aimT; property int left: 0; interval: 130; onTriggered: { if (flick.moving || !page.hitRow) return; page.aim(); if (--left > 0) restart() } }      // сторінка ще дозавантажується й росте — наздоганяємо рядок
    Timer { id: hitOff; interval: 2600; onTriggered: page.hitRow = null }

    function reload() { if (!getP.running) getP.running = true }
    Component.onCompleted: reload()
    onVisibleChanged: if (visible) reload()

    // зміни — в черзі, по одній (повзунок шле значення, коли його відпустили, або через 250 мс)
    property var queue: []
    // «list»: пункти беруться зі значень бекенда (optionsKey) — пристрої звуку, Bluetooth, мережі…
    function listOf(it) { const l = it.optionsKey ? page.val(it.optionsKey, []) : (it.options || []); return Array.isArray(l) ? l : [] }
    function act(k, v) { setVal(k, v); reloadSoon.restart() }
    function reloadLater() { reloadSoon.restart() }

    // ключі цієї сторінки, які можна скинути (без вибору пристроїв, гучності, дій зі списків)
    readonly property var noReset: ["audio.out", "audio.in", "audio.vol_out", "audio.vol_in", "net.wifi", "net.action",
                                    "bt.power", "bt.action", "display.brightness", "kbd"]
    readonly property var resetKeys: {
        const out = []
        for (const sec of (schema || []))
            for (const it of (sec.items || [])) {
                if (it.type === "displays") { out.push("monitors"); continue }
                if (it.type === "themes") { out.push("theme"); continue }
                if (!it.key || it.type === "button" || it.type === "note" || it.type === "list" || it.type === "kbdlight") continue
                if (noReset.indexOf(it.key) >= 0 || out.indexOf(it.key) >= 0) continue
                out.push(it.key)
            }
        return out
    }
    Process {
        id: resetP
        onExited: { page.note = Tr.t("Скинуто до заводських"); noteTimer.restart(); page.reload() }
    }

    function setVal(k, v) {
        const nv = Object.assign({}, vals)
        nv[k] = v
        vals = nv
        const q = queue.filter(x => x.k !== k)
        q.push({ k: k, v: v })
        queue = q
        pump()
    }
    function pump() {
        if (setP.running || !queue.length) return
        const it = queue[0]
        queue = queue.slice(1)
        setP.command = [ctl, "set", it.k, String(it.v)]
        setP.running = true
    }

    property var allLayouts: Vals.lists.layouts || []
    Process {
        id: layP
        running: true
        command: [page.ctl, "layouts"]
        stdout: StdioCollector { onStreamFinished: { try { const l = JSON.parse(text); page.allLayouts = l; Vals.putList("layouts", l) } catch (e) {} } }
    }
    // теми робочого столу (сторінка «Теми»)
    property var themeList: Vals.lists.themes || []
    readonly property bool hasThemes: JSON.stringify(schema).indexOf('"themes"') >= 0
    Process {
        id: thP
        running: page.hasThemes
        command: [Quickshell.env("HOME") + "/.config/wallpapers_QS/tools/theme", "list"]
        stdout: StdioCollector { onStreamFinished: { try { const l = JSON.parse(text); page.themeList = l; Vals.putList("themes", l) } catch (e) {} } }
    }
    Timer { id: thReload; interval: 3500; onTriggered: { thP.running = false; thP.running = true } }

    // монітори (сторінка «Екран» → «Дисплеї»)
    property var monitors: Vals.lists.monitors || []
    readonly property bool hasDisplays: JSON.stringify(schema).indexOf('"displays"') >= 0
    Process {
        id: monP
        running: page.hasDisplays
        command: [page.ctl, "monitors"]
        stdout: StdioCollector { onStreamFinished: { try { const l = JSON.parse(text); page.monitors = l; Vals.putList("monitors", l) } catch (e) {} } }
    }
    Timer { id: monReload; interval: 900; onTriggered: { monP.running = false; monP.running = true } }
    Process {
        id: monSet
        stdout: StdioCollector {
            onStreamFinished: {
                try { const j = JSON.parse(text); page.note = j.ok ? Tr.t("Застосовано ✓") : (Tr.t("Помилка: ") + (j.error || "")) } catch (e) {}
                noteTimer.restart(); monReload.restart()
            }
        }
    }
    function setDisplay(name, obj) {
        if (monSet.running) return
        monSet.command = [page.ctl, "display", name, JSON.stringify(obj)]
        monSet.running = true
    }

    // теми курсора (галерея з прев'ю) — тільки якщо на сторінці є такий рядок
    property var cursorThemes: Vals.lists.cursors || []
    readonly property bool hasCursors: JSON.stringify(schema).indexOf('"cursors"') >= 0
    Process {
        id: curP
        running: page.hasCursors
        command: [page.ctl, "cursors"]
        stdout: StdioCollector { onStreamFinished: { try { const l = JSON.parse(text); page.cursorThemes = l; Vals.putList("cursors", l) } catch (e) {} } }
    }
    function layoutName(code) { const l = allLayouts.find(x => x.code === code); return l ? l.name : code }
    function curLayouts(key) { return String(val(key, "")).split(",").map(x => x.trim()).filter(x => x.length) }
    function setLayouts(key, list) { setVal(key, list.join(", ")) }

    // час «ГГ:ХХ» → зсунути на delta хвилин
    function addMin(t, delta) {
        const m = /^(\d{1,2}):(\d{2})$/.exec(String(t)) || [0, "20", "00"]
        let mins = (parseInt(m[1]) * 60 + parseInt(m[2]) + delta + 1440) % 1440
        const h = Math.floor(mins / 60), mm = mins % 60
        return (h < 10 ? "0" : "") + h + ":" + (mm < 10 ? "0" : "") + mm
    }

    Process {
        id: getP
        command: [page.ctl, "get"]
        stdout: StdioCollector {
            onStreamFinished: { try { const j = JSON.parse(text); if (j.ok) { page.vals = j.values; Vals.put(j.values) } } catch (e) {} ; page.loaded = true }
        }
    }
    Connections { target: Tr; function onLangChanged() { page.reload(); layP.running = true; if (page.hasThemes) thP.running = true; if (page.hasCursors) curP.running = true } }
    property bool loaded: Object.keys(Vals.v).length > 0
    Process {
        id: setP
        stdout: StdioCollector {
            onStreamFinished: {
                try { const j = JSON.parse(text); page.note = j.ok ? (j.msg || Tr.t("Збережено ✓")) : (Tr.t("Помилка: ") + (j.error || "")) } catch (e) {}
                noteTimer.restart()
            }
        }
        // після останньої зміни — перечитати значення (живі підказки: ліміт заряду, відеокарта, профіль)
        onExited: { if (page.queue.length) page.pump(); else page.reload() }
    }
    Timer { id: reloadSoon; interval: 1200; onTriggered: page.reload() }
    // «живі» сторінки (звук, мережа, Bluetooth) — оновлюються самі, поки відкриті
    property bool live: false
    Timer { interval: 4000; repeat: true; running: page.live && page.visible; onTriggered: page.reload() }
    Timer { id: noteTimer; interval: 1800; onTriggered: page.note = "" }

    // «Збережено ✓» — плашка-сповіщення з фоном унизу по центру (раніше текст налазив на налаштування)
    Rectangle {
        id: toast
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: page.note.length ? 14 : -4
        Behavior on anchors.bottomMargin { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        width: toastText.implicitWidth + 28; height: 30; radius: 15
        color: Theme.bg0
        Glass { rim: 0.6; lens: 5 }
        opacity: page.note.length ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        visible: opacity > 0
        z: 50
        Text { font.family: Theme.mono;
            id: toastText
            anchors.centerIn: parent
            text: page.note
            color: page.note.indexOf(Tr.t("Помилка")) === 0 ? Theme.danger : Theme.text
            font.pixelSize: Theme.px(12); font.weight: Font.DemiBold
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.rightMargin: 14          // місце для смуги прокрутки
        opacity: page.loaded ? 1 : 0            // найперший запуск: м'яко проступає, щойно є справжні значення
        Behavior on opacity { NumberAnimation { duration: 260 } }
        contentHeight: col.implicitHeight + 20
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: flick.width - 4
            spacing: 20

            Repeater {
                // прапорці рядком: сторінка перебудовується, лише коли щось справді з'явилось чи зникло, а не на кожне оновлення значень
                readonly property string flags: page.schema.map(x => page.has(x) ? "1" : "0").join("")
                model: { const f = flags; return page.schema.filter((x, i) => f[i] === "1") }
                Column {
                    id: sec
                    required property var modelData
                    width: col.width
                    spacing: 6

                    SectionTitle { title: Tr.t(sec.modelData.title); icon: sec.modelData.icon || ""; width: parent.width }

                    Rectangle {
                        width: parent.width
                        height: rows.implicitHeight + 12
                        radius: Theme.radius
                        color: Theme.panel
                        Glass { rim: 0.3; lens: 6 }

                        Column {
                            id: rows
                            x: 14; y: 6
                            width: parent.width - 28

                            Repeater {
                                readonly property string flags: sec.modelData.items.map(x => page.has(x) ? "1" : "0").join("")
                                model: { const f = flags; return sec.modelData.items.filter((x, i) => f[i] === "1") }
                                Item {
                                    id: row
                                    required property var modelData
                                    required property int index
                                    readonly property var it: modelData
                                    readonly property bool isRow: true
                                    width: rows.width
                                    Rectangle { anchors.fill: parent; anchors.leftMargin: -8; anchors.rightMargin: -8; anchors.topMargin: 2; anchors.bottomMargin: 2; radius: 12; color: Theme.accent
                                                opacity: page.hitRow === row ? 0.18 : 0; Behavior on opacity { NumberAnimation { duration: 300 } } }
                                    property bool open: false        // розгорнутий список (розкладки)
                                    height: it.type === "slider" ? (it.hint ? 80 : 68)
                                          : it.type === "layouts" ? 58 + (open ? 250 : 0)
                                          : it.type === "cursors" ? 68 + Math.ceil(Math.max(1, page.cursorThemes.length) / 4) * 98
                                          : it.type === "fonts" ? (it.hint ? 62 : 46) + Math.ceil(it.options.length / 3) * 72
                                          : it.type === "displays" ? 68 + dispCol.implicitHeight
                                          : it.type === "themes" ? 68 + Math.ceil(Math.max(1, page.themeList.length) / 3) * Math.round((rows.width - 28) / 3 * 9 / 16 + 36 + 14)
                                          : it.type === "kbdlight" ? (kbLoader.item && kbLoader.item.present ? 24 + kbLoader.item.height : 44)
                                          : it.type === "mousebinds" ? (mbLoader.item ? mbLoader.item.implicitHeight + 24 : 60)
                                          : it.type === "colors" ? 84
                                          : it.type === "chips" ? 52 + chips.implicitHeight
                                          : it.type === "list" ? (it.label ? 40 : 8) + Math.max(1, page.listOf(it).length) * 52 + 6
                                          : (it.hint || it.hintKey ? 60 : 50) + (hintT.lineCount > 1 ? hintT.height * (1 - 1 / hintT.lineCount) : 0)      // довге пояснення — на кілька рядків
                                    readonly property bool plain: ["toggle", "choice", "button", "note", "text", "time"].includes(it.type)
                                    Behavior on height { enabled: !row.plain; NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
                                    clip: it.type === "layouts"

                                    Rectangle {          // роздільник між рядками
                                        visible: row.index > 0
                                        width: parent.width; height: 1
                                        color: Theme.strokeSoft
                                    }

                                    Column {
                                        visible: row.it.type !== "slider"
                                        y: row.it.type === "fonts" || row.it.type === "colors" || row.it.type === "chips" || row.it.type === "layouts" || row.it.type === "cursors" || row.it.type === "displays" || row.it.type === "themes" || row.it.type === "list" ? 10 : (row.height - height) / 2
                                        // ширина підпису = усе місце зліва від елемента керування (раніше фіксовані 170/300 px
                                        // обрізали текст трикрапкою, хоча місця вистачало)
                                        width: Math.max(120, parent.width - 16 - (
                                                   row.it.type === "toggle" ? 56
                                                 : row.it.type === "choice" ? choiceRow.width
                                                 : row.it.type === "layouts" ? layoutsRow.width
                                                 : row.it.type === "time" ? timeRow.width
                                                 : row.it.type === "text" ? (row.it.width || 240)
                                                 : row.it.type === "button" ? buttonCtl.width
                                                 : row.it.type === "fonts" || row.it.type === "colors" || row.it.type === "chips" || row.it.type === "note" || row.it.type === "cursors" || row.it.type === "displays" || row.it.type === "kbdlight" || row.it.type === "themes" || row.it.type === "list" || row.it.type === "mousebinds" ? 0
                                                 : 300))
                                        spacing: 2
                                        // labelKey — напис під конкретне залізо (напр. «60 Гц замість 144» — частота з монітора)
                                        Text { font.family: Theme.mono; text: row.it.labelKey ? String(page.val(row.it.labelKey, Tr.t(row.it.label))) : Tr.t(row.it.label || ""); color: Theme.text; font.pixelSize: Theme.px(13); width: parent.width; elide: Text.ElideRight }
                                        Text { id: hintT; font.family: Theme.mono;
                                            // hintKey — підказка береться зі значень бекенда (живий стан: ліміт заряду, відеокарта…)
                                            readonly property string t: row.it.hintKey ? String(page.val(row.it.hintKey, "")) : Tr.t(row.it.hint || "")
                                            visible: t.length > 0; text: t
                                            color: Theme.textMute; font.pixelSize: Theme.px(11); width: parent.width; elide: Text.ElideRight
                                            wrapMode: row.plain ? Text.WordWrap : Text.NoWrap; maximumLineCount: row.plain ? 3 : 1
                                        }
                                    }

                                    // ── перемикач ──
                                    Toggle {
                                        visible: row.it.type === "toggle"
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        checked: page.val(row.it.key, false) === true || page.val(row.it.key, 0) === 1
                                        onToggled: (v) => page.setVal(row.it.key, v)
                                    }

                                    // ── список пристроїв / з'єднань: рядок = іконка, назва, опис; клік — вибрати; свої кнопки ──
                                    Column {
                                        visible: row.it.type === "list"
                                        x: 0; y: row.it.label ? 38 : 6
                                        width: parent.width
                                        spacing: 4
                                        Text { font.family: Theme.mono;
                                            visible: page.listOf(row.it).length === 0
                                            text: Tr.t(row.it.empty || "нічого не знайдено"); color: Theme.textMute; font.pixelSize: Theme.px(12)
                                            height: 44; verticalAlignment: Text.AlignVCenter; leftPadding: 6
                                        }
                                        Repeater {
                                            model: row.it.type === "list" ? page.listOf(row.it).length : 0
                                            Rectangle {
                                                id: li
                                                required property int index
                                                readonly property var e: page.listOf(row.it)[index] || ({})
                                                width: parent.width; height: 48; radius: 12
                                                color: e.on ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                                                     : (lma.containsMouse && row.it.key ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.07) : "transparent")
                                                border.width: e.on ? 1 : 0
                                                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                                                Behavior on color { ColorAnimation { duration: 180 } }
                                                MouseArea { id: lma; anchors.fill: parent; hoverEnabled: true
                                                            cursorShape: row.it.key ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                            onClicked: if (row.it.key && !li.e.on) page.act(row.it.key, li.e.v) }
                                                Rectangle {
                                                    x: 8; anchors.verticalCenter: parent.verticalCenter
                                                    width: 32; height: 32; radius: 10
                                                    color: li.e.on ? Theme.accent : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.08)
                                                    Glyph { anchors.centerIn: parent; text: li.e.icon || "\uf111"; font.pixelSize: Theme.px(15)
                                                           color: li.e.on ? Theme.bg0 : Theme.text }
                                                }
                                                Column {
                                                    x: 50; anchors.verticalCenter: parent.verticalCenter
                                                    width: parent.width - 58 - btns.width - 8
                                                    spacing: 1
                                                    Text { font.family: Theme.mono; width: parent.width; text: li.e.t || ""; color: Theme.text; font.pixelSize: Theme.px(13); font.weight: Font.DemiBold; elide: Text.ElideRight }
                                                    Text { font.family: Theme.mono; width: parent.width; text: li.e.sub || ""; visible: text.length > 0; color: Theme.textMute; font.pixelSize: Theme.px(11); elide: Text.ElideRight }
                                                }
                                                Row {
                                                    id: btns
                                                    anchors.right: parent.right; anchors.rightMargin: 8
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    spacing: 6
                                                    Repeater {
                                                        model: li.e.buttons || []
                                                        Rectangle {
                                                            required property var modelData
                                                            readonly property var b: modelData
                                                            width: btxt.implicitWidth + 20; height: 30; radius: 15
                                                            color: b.on ? Theme.accent : (bma.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.05))
                                                            border.width: b.on ? 0 : 1; border.color: Theme.stroke
                                                            Text { font.family: Theme.mono; id: btxt; anchors.centerIn: parent; text: b.t; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold
                                                                   color: b.on ? Theme.bg0 : (b.danger ? Theme.danger : Theme.text) }
                                                            MouseArea { id: bma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                                        onClicked: page.act(row.it.actKey || "list.action", b.act) }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // ── вибір ──
                                    Row {
                                        id: choiceRow
                                        visible: row.it.type === "choice"
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 6
                                        Repeater {
                                            model: row.it.type === "choice" ? row.it.options : []
                                            Rectangle {
                                                required property var modelData
                                                readonly property bool on: String(page.val(row.it.key, "")).replace("[[EMPTY]]", "") === String(modelData.v)
                                                width: lbl.implicitWidth + 22; height: 30; radius: 15
                                                color: on ? Theme.accent : (cma.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.05))
                                                border.width: on ? 0 : 1
                                                border.color: Theme.stroke
                                                Behavior on color { ColorAnimation { duration: 180 } }
                                                Text { font.family: Theme.mono; id: lbl; anchors.centerIn: parent; text: modelData.tKey ? String(page.val(modelData.tKey, Tr.t(modelData.t))) : modelData.own ? modelData.t : Tr.t(modelData.t)
                                                       font.pixelSize: Theme.px(12); font.weight: Font.DemiBold; color: on ? Theme.bg0 : Theme.text }
                                                MouseArea { id: cma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.setVal(row.it.key, modelData.v) }
                                            }
                                        }
                                    }

                                    // ── розкладки: «пігулки» з ✕ + «Додати» зі списком ──
                                    Row {
                                        id: layoutsRow
                                        visible: row.it.type === "layouts"
                                        anchors.right: parent.right
                                        y: 13
                                        spacing: 6
                                        Repeater {
                                            model: row.it.type === "layouts" ? page.curLayouts(row.it.key) : []
                                            Rectangle {
                                                required property string modelData
                                                required property int index
                                                height: 30; radius: 15
                                                width: lt.implicitWidth + 44
                                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                                                border.width: 1; border.color: Theme.stroke
                                                Text { font.family: Theme.mono; id: lt; x: 10; anchors.verticalCenter: parent.verticalCenter; text: (index + 1) + ". " + page.layoutName(modelData); color: Theme.text; font.pixelSize: Theme.px(12) }
                                                Text { font.family: Theme.mono;
                                                    anchors.right: parent.right; anchors.rightMargin: 9; anchors.verticalCenter: parent.verticalCenter
                                                    text: "✕"; font.pixelSize: Theme.px(12)
                                                    color: xm.containsMouse ? Theme.danger : Theme.textMute
                                                    visible: page.curLayouts(row.it.key).length > 1
                                                    MouseArea { id: xm; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                        onClicked: page.setLayouts(row.it.key, page.curLayouts(row.it.key).filter(x => x !== modelData)) }
                                                }
                                            }
                                        }
                                        Rectangle {
                                            height: 30; radius: 15; width: addT.implicitWidth + 22
                                            color: row.open ? Theme.accent : (am.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.05))
                                            border.width: row.open ? 0 : 1; border.color: Theme.stroke
                                            Text { font.family: Theme.mono; id: addT; anchors.centerIn: parent; text: row.open ? Tr.t("Готово") : Tr.t("+ Додати"); font.pixelSize: Theme.px(12); font.weight: Font.DemiBold; color: row.open ? Theme.bg0 : Theme.text }
                                            MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { row.open = !row.open; if (row.open) { lsearch.text = ""; lsearch.forceActiveFocus() } } }
                                        }
                                    }
                                    Rectangle {
                                        visible: row.it.type === "layouts" && row.open
                                        x: 0; y: 56
                                        width: parent.width; height: 240; radius: 12
                                        color: Qt.rgba(0, 0, 0, 0.22)
                                        border.width: 1; border.color: Theme.strokeSoft
                                        Rectangle {
                                            x: 8; y: 8; width: parent.width - 16; height: 32; radius: 16
                                            color: Qt.rgba(1, 1, 1, 0.05); border.width: 1; border.color: lsearch.activeFocus ? Theme.accent : Theme.stroke
                                            TextInput { font.family: Theme.mono;
                                                id: lsearch
                                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                                verticalAlignment: TextInput.AlignVCenter
                                                color: Theme.text; font.pixelSize: Theme.px(13)
                                                Text { font.family: Theme.mono; anchors.verticalCenter: parent.verticalCenter; visible: !lsearch.text.length; text: Tr.t("Пошук розкладки…"); color: Theme.textMute; font.pixelSize: Theme.px(13) }
                                            }
                                        }
                                        ListView {
                                            x: 8; y: 44; width: parent.width - 16; height: parent.height - 52
                                            clip: true
                                            boundsBehavior: Flickable.StopAtBounds
                                            model: page.allLayouts.filter(l => {
                                                const q = lsearch.text.trim().toLowerCase()
                                                return !q.length || l.name.toLowerCase().indexOf(q) >= 0 || l.code.indexOf(q) >= 0
                                            })
                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property bool has: page.curLayouts(row.it.key).indexOf(modelData.code) >= 0
                                                width: ListView.view.width; height: 32; radius: 8
                                                color: lm.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10) : "transparent"
                                                Text { font.family: Theme.mono; x: 10; anchors.verticalCenter: parent.verticalCenter; text: has ? "✓" : ""; color: Theme.accent; font.weight: Font.DemiBold }
                                                Text { font.family: Theme.mono; x: 32; anchors.verticalCenter: parent.verticalCenter; text: modelData.name; color: has ? Theme.accent : Theme.text; font.pixelSize: Theme.px(13) }
                                                Text { font.family: Theme.mono; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: modelData.code; color: Theme.textMute; font.pixelSize: Theme.px(11) }
                                                MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: { if (!has) page.setLayouts(row.it.key, page.curLayouts(row.it.key).concat([modelData.code])) } }
                                            }
                                        }
                                    }

                                    // ── час: ГГ:ХХ зі стрілками / коліщатком + швидкі варіанти ──
                                    Row {
                                        id: timeRow
                                        visible: row.it.type === "time"
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 6
                                        Repeater {
                                            model: row.it.type === "time" ? (row.it.presets || []) : []
                                            Rectangle {
                                                required property string modelData
                                                readonly property bool on: String(page.val(row.it.key, "")) === modelData
                                                width: 52; height: 30; radius: 15
                                                color: on ? Theme.accent : (pm.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.05))
                                                border.width: on ? 0 : 1; border.color: Theme.stroke
                                                Text { font.family: Theme.mono; anchors.centerIn: parent; text: modelData; font.pixelSize: Theme.px(11); color: on ? Theme.bg0 : Theme.textDim }
                                                MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.setVal(row.it.key, modelData) }
                                            }
                                        }
                                        Rectangle {
                                            width: 112; height: 34; radius: 17
                                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.08)
                                            border.width: 1; border.color: Theme.accent
                                            Row {
                                                anchors.centerIn: parent
                                                spacing: 2
                                                Repeater {
                                                    model: row.it.type === "time" ? [{ part: "h", step: 60 }, { part: "sep" }, { part: "m", step: 5 }] : []
                                                    Item {
                                                        required property var modelData
                                                        width: modelData.part === "sep" ? 8 : 40; height: 30
                                                        readonly property string t: String(page.val(row.it.key, "20:00"))
                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: modelData.part === "sep" ? ":" : (modelData.part === "h" ? t.split(":")[0] : t.split(":")[1])
                                                            color: Theme.text; font.pixelSize: Theme.px(16); font.weight: Font.DemiBold; font.family: Theme.mono
                                                        }
                                                        MouseArea {
                                                            visible: modelData.part !== "sep"
                                                            anchors.fill: parent
                                                            cursorShape: Qt.SizeVerCursor
                                                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                            onWheel: (w) => { if (!(w.modifiers & Qt.ControlModifier)) { w.accepted = false; return }   // без Ctrl — гортати
                                                                              page.setVal(row.it.key, page.addMin(t, (w.angleDelta.y > 0 ? 1 : -1) * modelData.step)) }
                                                            onClicked: (m) => page.setVal(row.it.key, page.addMin(t, (m.button === Qt.RightButton ? -1 : 1) * modelData.step))
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // ── текст ──
                                    Rectangle {
                                        visible: row.it.type === "text"
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: row.it.width || 240; height: 32; radius: 16
                                        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.06)
                                        border.width: ti.activeFocus ? 1 : 1
                                        border.color: ti.activeFocus ? Theme.accent : Theme.stroke
                                        TextInput { font.family: Theme.mono;
                                            id: ti
                                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                            verticalAlignment: TextInput.AlignVCenter
                                            color: Theme.text; font.pixelSize: Theme.px(13); selectByMouse: true
                                            text: row.it.type === "text" ? String(page.val(row.it.key, "")) : ""
                                            onAccepted: page.setVal(row.it.key, text)
                                        }
                                    }

                                    // ── кнопка ──
                                    Btn {
                                        id: buttonCtl
                                        visible: row.it.type === "button"
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: Tr.t(row.it.text || "Відкрити")
                                        onClicked: { Quickshell.execDetached(["sh", "-c", row.it.cmd]); reloadSoon.restart() }
                                    }

                                    // ── кнопки миші → дії (MouseBinds.qml) ──
                                    Loader {
                                        id: mbLoader
                                        active: row.it.type === "mousebinds"
                                        x: 0; y: 12
                                        width: parent.width
                                        sourceComponent: MouseBinds { page: page }
                                    }

                                    // ── підсвітка клавіатури (спільний компонент KbdLight.qml, той самий, що в боковій панелі) ──
                                    Loader {
                                        id: kbLoader
                                        active: row.it.type === "kbdlight"          // лише в цьому рядку (не в кожному)
                                        x: 0; y: 12
                                        width: parent.width
                                        sourceComponent: KbdLight {
                                            id: kbl
                                            Column {
                                                width: kbl.width; spacing: 14
                                                SettingSlider {
                                                    width: parent.width; label: Tr.t("Яскравість підсвітки")
                                                    from: 0; to: Math.max(1, kbl.maxB); step: 1; suffix: Tr.t(" з ") + kbl.maxB; zeroText: Tr.t("вимкнено")
                                                    value: kbl.cur
                                                    onMoved: v => kbl.setLevel(v)
                                                }
                                                KbdFx {
                                                    width: parent.width; kb: kbl
                                                    font: Theme.mono; px: n => Skin.px(n)
                                                    cAccent: Theme.accent; cText: Theme.text; cSub: Theme.textMute; cTrack: Theme.a(Theme.text, 0.08)
                                                }
                                            }
                                        }
                                    }
                                    Text { font.family: Theme.mono;
                                        visible: row.it.type === "kbdlight" && !(kbLoader.item && kbLoader.item.present)
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: Tr.t("У цього ноутбука немає керованої підсвітки клавіатури")
                                        color: Theme.textMute; font.pixelSize: Theme.px(12)
                                    }

                                    // ── кольори: кружечки + смужка відтінків ──
                                    Row {
                                        visible: row.it.type === "colors"
                                        x: 2; y: 42; width: parent.width - 4; spacing: 10
                                        Repeater {
                                            model: row.it.type === "colors" ? row.it.options : []
                                            Rectangle {
                                                id: sw
                                                required property var modelData
                                                readonly property bool on: String(page.val(row.it.key, "")).toLowerCase() === modelData
                                                width: 30; height: 30; radius: 15; color: modelData
                                                border.width: on ? 3 : 1; border.color: on ? Theme.text : Theme.stroke
                                                scale: swm.pressed ? 0.86 : on || swm.containsMouse ? 1.12 : 1
                                                Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                                                MouseArea { id: swm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.setVal(row.it.key, sw.modelData) }
                                            }
                                        }
                                        Rectangle {
                                            id: hue
                                            readonly property color cur: row.it.type === "colors" ? page.val(row.it.key, "#ff8a00") : "#ff8a00"
                                            property real drag: -1
                                            width: parent.width - x; height: 14; radius: 7; anchors.verticalCenter: parent.verticalCenter
                                            gradient: Gradient {
                                                orientation: Gradient.Horizontal
                                                GradientStop { position: 0; color: "#ff0000" }
                                                GradientStop { position: 0.167; color: "#ffff00" }
                                                GradientStop { position: 0.333; color: "#00ff00" }
                                                GradientStop { position: 0.5; color: "#00ffff" }
                                                GradientStop { position: 0.667; color: "#0000ff" }
                                                GradientStop { position: 0.833; color: "#ff00ff" }
                                                GradientStop { position: 1; color: "#ff0000" }
                                            }
                                            Rectangle {
                                                width: 22; height: 22; radius: 11; anchors.verticalCenter: parent.verticalCenter
                                                x: (hue.width - width) * (hue.drag >= 0 ? hue.drag : Math.max(0, hue.cur.hsvHue))
                                                color: hue.drag >= 0 ? Qt.hsva(hue.drag, 1, 1, 1) : hue.cur
                                                border.width: 3; border.color: "white"
                                                scale: hum.pressed ? 1.2 : 1
                                                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                                            }
                                            MouseArea {
                                                id: hum
                                                anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; preventStealing: true
                                                function put(m) { hue.drag = Math.max(0, Math.min(0.999, (m.x - 8) / hue.width)); hueT.restart() }
                                                function send() { page.setVal(row.it.key, String(Qt.hsva(hue.drag, 1, 1, 1))) }
                                                onPressed: (m) => put(m)
                                                onPositionChanged: (m) => put(m)
                                                onReleased: { hueT.stop(); send(); hue.drag = -1 }
                                                Timer { id: hueT; interval: 180; onTriggered: hum.send() }
                                            }
                                        }
                                    }

                                    // ── «чипи»: багато варіантів, що переносяться рядками ──
                                    Flow {
                                        id: chips
                                        visible: row.it.type === "chips"
                                        x: 0; y: 40; width: parent.width; spacing: 6
                                        Repeater {
                                            model: row.it.type === "chips" ? page.listOf(row.it).length : 0
                                            Rectangle {
                                                required property int index
                                                readonly property var o: page.listOf(row.it)[index] || ({ v: "", t: "" })
                                                readonly property bool on: String(page.val(row.it.key, "")) === o.v
                                                width: chT.implicitWidth + 22; height: 30; radius: 15
                                                color: on ? Theme.accent : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, chM.containsMouse ? 0.13 : 0.05)
                                                border.width: on ? 0 : 1; border.color: Theme.stroke
                                                scale: chM.pressed ? 0.94 : 1
                                                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                                                Behavior on color { ColorAnimation { duration: 180 } }
                                                Text { id: chT; anchors.centerIn: parent; text: Tr.t(parent.o.t); font.family: Theme.mono; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold
                                                       color: parent.on ? Theme.bg0 : Theme.text }
                                                MouseArea { id: chM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.setVal(row.it.key, parent.o.v) }
                                            }
                                        }
                                    }

                                    // ── шрифти: картки зі зразком ──
                                    Flow {
                                        visible: row.it.type === "fonts"
                                        x: 0; y: row.it.hint ? 58 : 40; width: parent.width; spacing: 8
                                        Repeater {
                                            model: row.it.type === "fonts" ? row.it.options : []
                                            Rectangle {
                                                required property var modelData
                                                readonly property bool on: String(page.val(row.it.key, "")) === modelData.v
                                                width: Math.floor((parent.width - 16) / 3); height: 64; radius: 14
                                                color: on ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16) : fma.containsMouse ? Theme.panelHi : "transparent"
                                                border.width: on ? 2 : 1; border.color: on ? Theme.accent : Theme.stroke
                                                Behavior on color { ColorAnimation { duration: 180 } }
                                                Text { x: 14; y: 9; width: parent.width - 24; elide: Text.ElideRight; text: Tr.t(row.it.sample); color: Theme.text
                                                       readonly property bool th: parent.modelData.v === "theme"
                                                       readonly property var o: Skin.own
                                                       readonly property int part: row.it.key === "ui.font_head" ? 1 : row.it.key === "ui.font_digits" ? 2 : 0
                                                       font.family: th ? [o.b, o.h, o.n][part] : parent.modelData.v || Theme.mono; font.pixelSize: Math.round(18 * (th ? [o.bk, o.hk, o.nk][part] : 1)); font.weight: th ? [Font.DemiBold, o.hw, o.nw][part] : parent.modelData.v === "Doto" ? Font.Black : Font.DemiBold }
                                                Text { x: 14; y: 38; text: Tr.t(parent.modelData.t); color: Theme.textMute; font.family: Theme.mono; font.pixelSize: 12 }
                                                MouseArea { id: fma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.setVal(row.it.key, parent.modelData.v) }
                                            }
                                        }
                                    }

                                    // ── галерея тем ──
                                    Flow {
                                        visible: row.it.type === "themes"
                                        x: 0; y: 58
                                        width: parent.width
                                        spacing: 14
                                        Repeater {
                                            model: row.it.type === "themes" ? page.themeList : []
                                            Item {
                                                id: tcard
                                                required property var modelData
                                                readonly property var t: modelData
                                                width: Math.floor((parent.width - 28) / 3); height: Math.round(width * 9 / 16) + 36
                                                scale: tma.pressed ? 0.97 : 1
                                                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                                Rectangle {
                                                    id: tthumb
                                                    width: parent.width; height: width * 9 / 16; radius: 14
                                                    color: tcard.t.palette.bg
                                                    // картинка з ПО-СПРАВЖНЬОМУ заокругленими кутами (clip обрізає лише прямокутником —
                                                    // кути картинки вилазили за заокруглену рамку)
                                                    Image {
                                                        id: thImg
                                                        anchors.fill: parent; anchors.margins: 2
                                                        source: "file://" + tcard.t.thumb
                                                        fillMode: Image.PreserveAspectCrop
                                                        asynchronous: true
                                                        sourceSize.width: 480
                                                        mipmap: true          // чітке зменшення без «драбинок»
                                                        smooth: true
                                                        visible: false
                                                    }
                                                    Rectangle {
                                                        id: thMask
                                                        anchors.fill: thImg
                                                        radius: tthumb.radius - 2
                                                        layer.enabled: true
                                                        visible: false
                                                    }
                                                    MultiEffect {
                                                        anchors.fill: thImg
                                                        source: thImg
                                                        maskEnabled: true
                                                        maskSource: thMask
                                                        maskThresholdMin: 0.5
                                                        maskSpreadAtMin: 1.0
                                                    }
                                                    Rectangle {      // рамка — поверх картинки
                                                        anchors.fill: parent
                                                        radius: parent.radius
                                                        color: "transparent"
                                                        border.width: tcard.t.current ? 2 : 1
                                                        border.color: tcard.t.current ? tcard.t.palette.accent : Theme.strokeSoft
                                                    }
                                                    Rectangle {
                                                        visible: tcard.t.current
                                                        anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 8
                                                        height: 22; radius: 11; width: ctxt.implicitWidth + 16
                                                        color: Qt.rgba(0, 0, 0, 0.55)
                                                        Text { font.family: Theme.mono; id: ctxt; anchors.centerIn: parent; text: Tr.t("зараз"); color: "#ffffff"; font.pixelSize: Theme.px(11) }
                                                    }
                                                }
                                                Row {
                                                    anchors.top: tthumb.bottom; anchors.topMargin: 10
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    spacing: 8
                                                    scale: Math.min(1, (tcard.width - 4) / Math.max(1, implicitWidth))      // довга назва не вилазить за картку
                                                    Text { text: Tr.t(tcard.t.name); color: tcard.t.current ? Theme.accent : Theme.text
                                                           font.pixelSize: Theme.px(13); font.weight: Font.DemiBold; font.family: Theme.mono; anchors.verticalCenter: parent.verticalCenter }
                                                    Repeater {
                                                        model: [tcard.t.palette.accent, tcard.t.palette.accent2]
                                                        Rectangle { required property string modelData; width: 10; height: 10; radius: 5; color: modelData; anchors.verticalCenter: parent.verticalCenter }
                                                    }
                                                }
                                                MouseArea {
                                                    id: tma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        Quickshell.execDetached(["qs", "-p", Quickshell.env("HOME") + "/.config/wallpapers_QS/nshell/shell.qml", "ipc", "call", "themes", "apply", tcard.t.id])
                                                        thReload.restart()
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // ── дисплеї: картка на кожен монітор ──
                                    Column {
                                        id: dispCol
                                        visible: row.it.type === "displays"
                                        x: 0; y: 58
                                        width: parent.width
                                        spacing: 10
                                        Repeater {
                                            model: row.it.type === "displays" ? page.monitors : []
                                            Rectangle {
                                                id: mcard
                                                required property var modelData
                                                readonly property var m: modelData
                                                width: dispCol.width
                                                height: mc.implicitHeight + 24
                                                radius: 14
                                                color: Qt.rgba(0, 0, 0, 0.2)
                                                border.width: 1; border.color: Theme.strokeSoft
                                                component Chip: Rectangle {
                                                    id: ch
                                                    property string t: ""
                                                    property bool on: false
                                                    signal pick()
                                                    width: ctx.implicitWidth + 20; height: 30; radius: 15
                                                    color: on ? Theme.accent : (chm.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.05))
                                                    border.width: on ? 0 : 1; border.color: Theme.stroke
                                                    Behavior on color { ColorAnimation { duration: 180 } }
                                                    Text { font.family: Theme.mono; id: ctx; anchors.centerIn: parent; text: ch.t; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold; color: ch.on ? Theme.bg0 : Theme.text }
                                                    MouseArea { id: chm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ch.pick() }
                                                }
                                                Column {
                                                    id: mc
                                                    x: 14; y: 12; width: parent.width - 28
                                                    spacing: 10
                                                    Item {
                                                        width: parent.width; height: 36
                                                        Column {
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            Row {        // значок окремо (шрифт значків) — інакше він налазив на назву
                                                                spacing: 8
                                                                Glyph { text: m.builtin ? "󰌢" : "󰍹"; color: Theme.accent; font.pixelSize: Theme.px(15); anchors.verticalCenter: parent.verticalCenter }
                                                                Text { font.family: Theme.mono; text: (m.builtin ? Tr.t("Вбудований екран") : m.name) + (m.enabled ? "" : Tr.t("  · вимкнено")); color: Theme.text; font.pixelSize: Theme.px(14); font.weight: Font.DemiBold }
                                                            }
                                                            Text { font.family: Theme.mono; text: (m.desc ? m.desc + "  ·  " : "") + m.w + "×" + m.h; color: Theme.textMute; font.pixelSize: Theme.px(11) }
                                                        }
                                                        Toggle {
                                                            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                                            visible: page.monitors.length > 1
                                                            checked: m.enabled
                                                            onToggled: (v) => page.setDisplay(m.name, { enabled: v })
                                                        }
                                                    }
                                                    Flow {
                                                        width: parent.width; spacing: 6
                                                        visible: m.enabled
                                                        Text { font.family: Theme.mono; text: Tr.t("Режим"); color: Theme.textDim; font.pixelSize: Theme.px(12); width: 110; height: 30; verticalAlignment: Text.AlignVCenter }
                                                        Repeater {
                                                            model: m.modes.slice(0, 8)
                                                            Chip { required property string modelData; t: modelData.replace("@", " · ") + Tr.t(" Гц"); on: modelData === m.mode
                                                                   onPick: page.setDisplay(m.name, { mode: modelData }) }
                                                        }
                                                    }
                                                    Flow {
                                                        width: parent.width; spacing: 6
                                                        visible: m.enabled
                                                        Text { font.family: Theme.mono; text: Tr.t("Масштаб"); color: Theme.textDim; font.pixelSize: Theme.px(12); width: 110; height: 30; verticalAlignment: Text.AlignVCenter }
                                                        Repeater {
                                                            model: [1, 1.25, 1.5, 1.75, 2]
                                                            Chip { required property var modelData; t: Math.round(modelData * 100) + "%"; on: Math.abs(m.scale - modelData) < 0.01
                                                                   onPick: page.setDisplay(m.name, { scale: modelData }) }
                                                        }
                                                    }
                                                    Flow {
                                                        width: parent.width; spacing: 6
                                                        visible: m.enabled && page.monitors.length > 1 && !m.builtin
                                                        Text { font.family: Theme.mono; text: Tr.t("Розташування"); color: Theme.textDim; font.pixelSize: Theme.px(12); width: 110; height: 30; verticalAlignment: Text.AlignVCenter }
                                                        Repeater {
                                                            model: [ { v: "auto-right", t: Tr.t("Праворуч") }, { v: "auto-left", t: Tr.t("Ліворуч") }, { v: "auto-up", t: Tr.t("Зверху") },
                                                                     { v: "auto-down", t: Tr.t("Знизу") }, { v: "mirror", t: Tr.t("Дзеркало") } ]
                                                            Chip { required property var modelData; t: modelData.t; on: m.position === modelData.v
                                                                   onPick: page.setDisplay(m.name, { position: modelData.v }) }
                                                        }
                                                    }
                                                    Flow {
                                                        width: parent.width; spacing: 6
                                                        visible: m.enabled
                                                        Text { font.family: Theme.mono; text: Tr.t("Поворот"); color: Theme.textDim; font.pixelSize: Theme.px(12); width: 110; height: 30; verticalAlignment: Text.AlignVCenter }
                                                        Repeater {
                                                            model: [ { v: 0, t: Tr.t("Звичайно") }, { v: 1, t: "90°" }, { v: 2, t: "180°" }, { v: 3, t: "270°" } ]
                                                            Chip { required property var modelData; t: modelData.t; on: m.transform === modelData.v
                                                                   onPick: page.setDisplay(m.name, { transform: modelData.v }) }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                        Text { font.family: Theme.mono;
                                            visible: page.monitors.length < 2
                                            width: parent.width; wrapMode: Text.Wrap
                                            text: Tr.t("Підключи другий монітор (HDMI / USB-C) — тут з'являться його налаштування: увімкнення, роздільність, розташування, дзеркало.")
                                            color: Theme.textMute; font.pixelSize: Theme.px(11)
                                        }
                                    }

                                    // ── галерея тем курсора ──
                                    Flow {
                                        visible: row.it.type === "cursors"
                                        x: 0; y: 58
                                        width: parent.width
                                        spacing: 10
                                        Repeater {
                                            model: row.it.type === "cursors" ? page.cursorThemes : []
                                            Rectangle {
                                                required property var modelData
                                                readonly property bool on: String(page.val(row.it.key, "")) === modelData.id
                                                width: Math.floor((parent.width - 30) / 4); height: 88; radius: 14
                                                color: on ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16) : (tm.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.09) : Qt.rgba(0, 0, 0, 0.22))
                                                border.width: on ? 2 : 1
                                                border.color: on ? Theme.accent : Theme.strokeSoft
                                                scale: tm.pressed ? 0.97 : 1
                                                Behavior on color { ColorAnimation { duration: 180 } }
                                                Behavior on scale { NumberAnimation { duration: 120 } }
                                                Image {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    y: 10
                                                    width: Math.min(parent.width - 20, 160); height: Math.round(width / 4)
                                                    source: "file://" + modelData.preview
                                                    fillMode: Image.PreserveAspectFit
                                                    smooth: true
                                                    mipmap: true
                                                    cache: false
                                                }
                                                Text { font.family: Theme.mono;
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    anchors.bottom: parent.bottom; anchors.bottomMargin: 10
                                                    width: parent.width - 12
                                                    horizontalAlignment: Text.AlignHCenter
                                                    elide: Text.ElideRight
                                                    text: modelData.name
                                                    color: parent.on ? Theme.accent : Theme.text
                                                    font.pixelSize: Theme.px(12); font.weight: Font.DemiBold
                                                }
                                                MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: page.setVal(row.it.key, modelData.id) }
                                            }
                                        }
                                    }

                                    // ── повзунок ──
                                    SettingSlider {
                                        visible: row.it.type === "slider"
                                        width: parent.width
                                        anchors.verticalCenter: parent.verticalCenter
                                        label: Tr.t(row.it.label || "")
                                        hint: Tr.t(row.it.hint || "")
                                        from: row.it.from !== undefined ? row.it.from : 0
                                        to: row.it.to !== undefined ? row.it.to : 100
                                        step: row.it.step || 1
                                        decimals: row.it.decimals || 0
                                        suffix: Tr.t(row.it.suffix || "")
                                        zeroText: Tr.t(row.it.zeroText || "")
                                        readonly property real mul: row.it.mul || 1
                                        value: Number(page.val(row.it.key, 0)) / mul
                                        onMoved: (v) => { sendT.v = v; sendT.restart() }
                                        onReleased: { if (sendT.running) { sendT.stop(); page.setVal(row.it.key, sendT.v * mul) } }
                                        Timer { id: sendT; property real v: 0; interval: 250; onTriggered: page.setVal(row.it.key, v * parent.mul) }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ── на цьому пристрої такого заліза нема (сторінку відкрили напряму — з плитки чи пошуку) ──
            readonly property bool nothing: page.loaded && !page.schema.some(x => page.has(x))
            Text { font.family: Theme.mono
                visible: col.nothing
                width: col.width; topPadding: 60; horizontalAlignment: Text.AlignHCenter
                text: Tr.t("на цьому пристрої такого обладнання не знайдено"); color: Theme.textMute; font.pixelSize: Theme.px(13)
            }

            // ── скинути цей розділ до заводських (двоклік: «Скинути» → «Точно?») ──
            Item {
                visible: page.resetKeys.length > 0 && !col.nothing
                width: col.width; height: 64
                Rectangle { width: parent.width; height: 1; y: 8; color: Theme.strokeSoft }
                Btn {
                    id: resetBtn
                    property bool armed: false
                    anchors.right: parent.right; y: 22
                    text: armed ? Tr.t("Точно скинути? Натисни ще раз") : Tr.t("Скинути розділ до заводських")
                    icon: "\uf0e2"
                    danger: armed
                    onClicked: {
                        if (!armed) { armed = true; disarm.restart(); return }
                        armed = false
                        resetP.command = [page.ctl, "reset"].concat(page.resetKeys)
                        resetP.running = true
                    }
                    Timer { id: disarm; interval: 4000; onTriggered: resetBtn.armed = false }
                }
                Text { font.family: Theme.mono;
                    anchors.left: parent.left; anchors.verticalCenter: resetBtn.verticalCenter
                    width: parent.width - resetBtn.width - 16; elide: Text.ElideRight
                    text: Tr.t("усі налаштування цієї сторінки — як після встановлення")
                    color: Theme.textMute; font.pixelSize: Theme.px(11)
                }
            }
        }
    }
    ScrollPad { flick: flick; color: Theme.text; accent: Theme.accent }   // смуга прокрутки — тягни, щоб швидко гортати
}
