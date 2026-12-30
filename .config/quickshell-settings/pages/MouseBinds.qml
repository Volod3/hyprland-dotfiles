import QtQuick
import "../components"

// ═══════════════════════════════════════════════════════════════════
//  Кнопки миші: додаткові кнопки (бічні, середня, ще) та комбінації з Win/Ctrl/Alt/Shift → дія, скрипт чи команда.
//  Список зберігає usettings (mouse.binds) → user-settings.lua (hl.bind "mouse:NNN").
// ═══════════════════════════════════════════════════════════════════
Column {
    id: mb
    property var page                       // SchemaPage — звідти значення і setVal
    width: parent ? parent.width : 600
    spacing: 10

    readonly property var binds: page ? page.val("mouse.binds", []) : []
    readonly property var buttons: [
        { v: 274, t: Tr.t("Середня (колесо)") }, { v: 275, t: Tr.t("Бічна «назад»") }, { v: 276, t: Tr.t("Бічна «вперед»") },
        { v: 277, t: Tr.t("Додаткова 1") }, { v: 278, t: Tr.t("Додаткова 2") }, { v: 272, t: Tr.t("Ліва") }, { v: 273, t: Tr.t("Права") }
    ]
    readonly property var mods: [ { v: "SUPER", t: "Win" }, { v: "CTRL", t: "Ctrl" }, { v: "ALT", t: "Alt" }, { v: "SHIFT", t: "Shift" } ]
    readonly property var actions: [
        { v: "ws_next", t: Tr.t("Наступний стіл") }, { v: "ws_prev", t: Tr.t("Попередній стіл") }, { v: "minimize", t: Tr.t("Згорнути вікно") },
        { v: "close", t: Tr.t("Закрити вікно") }, { v: "fullscreen", t: Tr.t("На весь екран") }, { v: "float", t: Tr.t("Плаваюче вікно") },
        { v: "clipboard", t: Tr.t("Буфер обміну") }, { v: "sidepanel", t: Tr.t("Бокова панель") }, { v: "launcher", t: Tr.t("Запуск програм") },
        { v: "terminal", t: Tr.t("Термінал") }, { v: "screenshot", t: Tr.t("Знімок зони") }, { v: "lock", t: Tr.t("Заблокувати") },
        { v: "vol_up", t: Tr.t("Гучність +") }, { v: "vol_down", t: Tr.t("Гучність −") }, { v: "mute", t: Tr.t("Без звуку") },
        { v: "play", t: Tr.t("Пауза / грати") }, { v: "next", t: Tr.t("Наступний трек") }, { v: "prev", t: Tr.t("Попередній трек") },
        { v: "custom", t: Tr.t("Своя команда / скрипт…") }
    ]
    function nameOf(list, v) { const x = list.find(e => e.v === v); return x ? x.t : String(v) }
    function describe(b) {
        const m = (b.mods || []).map(x => nameOf(mb.mods, x))
        return m.concat([nameOf(mb.buttons, b.btn)]).join(" + ")
    }
    function save(list) { page.setVal("mouse.binds", JSON.stringify(list)); page.reloadLater() }

    // новий запис
    property int selBtn: 276
    property var selMods: []
    property string selAct: "ws_next"
    readonly property bool needMod: (selBtn === 272 || selBtn === 273) && selMods.length === 0

    component Chip: Rectangle {
        id: ch
        property string text: ""
        property bool on: false
        property bool danger: false
        signal pick()
        width: ct.implicitWidth + 22; height: 28; radius: 9
        color: on ? Theme.accent : (cm.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.05))
        border.width: on ? 0 : 1; border.color: Theme.stroke
        Behavior on color { ColorAnimation { duration: 140 } }
        Text { font.family: Theme.mono; id: ct; anchors.centerIn: parent; text: ch.text; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold
               color: ch.on ? Theme.bg0 : (ch.danger ? "#ff9db0" : Theme.text) }
        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ch.pick() }
    }

    // ── уже прив'язані ──
    Text { font.family: Theme.mono; text: Tr.t("Прив'язані кнопки"); color: Theme.text; font.pixelSize: Theme.px(13) }
    Text { font.family: Theme.mono;
        visible: mb.binds.length === 0
        text: Tr.t("поки нічого — бічні кнопки працюють як звичайно («назад» / «вперед» у браузері)")
        color: Theme.textMute; font.pixelSize: Theme.px(11); width: parent.width; wrapMode: Text.WordWrap
    }
    Repeater {
        model: mb.binds
        Rectangle {
            required property var modelData
            required property int index
            width: mb.width; height: 44; radius: 12
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.07)
            border.width: 1; border.color: Theme.strokeSoft
            Text { font.family: Theme.mono;
                x: 14; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 120; elide: Text.ElideRight
                text: "  " + mb.describe(modelData) + "   →   " + (modelData.act === "custom" ? (modelData.cmd || "") : mb.nameOf(mb.actions, modelData.act))
                color: Theme.text; font.pixelSize: Theme.px(13)
            }
            Chip { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                   text: Tr.t("Прибрати"); danger: true
                   onPick: { const l = mb.binds.slice(); l.splice(index, 1); mb.save(l) } }
        }
    }

    Rectangle { width: parent.width; height: 1; color: Theme.strokeSoft }

    // ── додати ──
    Text { font.family: Theme.mono; text: Tr.t("Додати"); color: Theme.text; font.pixelSize: Theme.px(13) }
    Rectangle {      // «натисни тут потрібну кнопку»
        width: parent.width; height: 46; radius: 12
        color: cap.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : Qt.rgba(0, 0, 0, 0.22)
        border.width: 1; border.color: cap.containsMouse ? Theme.accent : Theme.strokeSoft
        Text { font.family: Theme.mono; anchors.centerIn: parent; color: Theme.textMute; font.pixelSize: Theme.px(12)
               text: Tr.t("Наведи сюди і натисни потрібну кнопку миші — вона вибереться сама  ·  зараз: ") + mb.nameOf(mb.buttons, mb.selBtn) }
        MouseArea {
            id: cap; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.AllButtons
            onPressed: (m) => {
                const map = {}; map[Qt.MiddleButton] = 274; map[Qt.BackButton] = 275; map[Qt.ForwardButton] = 276
                map[Qt.ExtraButton3] = 277; map[Qt.ExtraButton4] = 278; map[Qt.ExtraButton5] = 279; map[Qt.ExtraButton6] = 280
                map[Qt.LeftButton] = 272; map[Qt.RightButton] = 273
                if (map[m.button] !== undefined) mb.selBtn = map[m.button]
            }
        }
    }
    Flow {
        width: parent.width; spacing: 6
        Text { font.family: Theme.mono; text: Tr.t("Кнопка:"); color: Theme.textMute; font.pixelSize: Theme.px(12); height: 28; verticalAlignment: Text.AlignVCenter; width: 70 }
        Repeater { model: mb.buttons
            Chip { required property var modelData; text: modelData.t; on: mb.selBtn === modelData.v; onPick: mb.selBtn = modelData.v } }
    }
    Flow {
        width: parent.width; spacing: 6
        Text { font.family: Theme.mono; text: Tr.t("Разом з:"); color: Theme.textMute; font.pixelSize: Theme.px(12); height: 28; verticalAlignment: Text.AlignVCenter; width: 70 }
        Repeater { model: mb.mods
            Chip { required property var modelData; text: modelData.t; on: mb.selMods.indexOf(modelData.v) >= 0
                   onPick: { const l = mb.selMods.slice(); const i = l.indexOf(modelData.v); if (i >= 0) l.splice(i, 1); else l.push(modelData.v); mb.selMods = l } } }
        Text { font.family: Theme.mono; text: mb.needMod ? Tr.t("ліва / права — лише разом з клавішею") : Tr.t("(можна нічого)"); color: mb.needMod ? "#ff9db0" : Theme.textMute
               font.pixelSize: Theme.px(11); height: 28; verticalAlignment: Text.AlignVCenter }
    }
    Flow {
        width: parent.width; spacing: 6
        Text { font.family: Theme.mono; text: Tr.t("Дія:"); color: Theme.textMute; font.pixelSize: Theme.px(12); height: 28; verticalAlignment: Text.AlignVCenter; width: 70 }
        Repeater { model: mb.actions
            Chip { required property var modelData; text: modelData.t; on: mb.selAct === modelData.v; onPick: mb.selAct = modelData.v } }
    }
    Rectangle {      // своя команда
        visible: mb.selAct === "custom"
        width: parent.width; height: 38; radius: 10
        color: Qt.rgba(0, 0, 0, 0.25); border.width: 1; border.color: cmd.activeFocus ? Theme.accent : Theme.strokeSoft
        TextInput {
            id: cmd
            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
            verticalAlignment: TextInput.AlignVCenter; clip: true
            color: Theme.text; font.pixelSize: Theme.px(13); font.family: Theme.mono
            selectByMouse: true
            Text { font.family: Theme.mono; visible: !cmd.text.length; anchors.verticalCenter: parent.verticalCenter; color: Theme.textMute; font.pixelSize: Theme.px(12)
                   text: Tr.t("команда або шлях до скрипта, напр.  ~/scripts/my.sh   або   firefox --new-window") }
        }
    }
    Row {
        spacing: 10
        Btn {
            text: Tr.t("Додати прив'язку")
            enabled: !mb.needMod && (mb.selAct !== "custom" || cmd.text.trim().length > 0)
            opacity: enabled ? 1 : 0.5
            onClicked: {
                const l = mb.binds.filter(b => !(b.btn === mb.selBtn && JSON.stringify((b.mods || []).slice().sort()) === JSON.stringify(mb.selMods.slice().sort())))
                const e = { btn: mb.selBtn, mods: mb.selMods.slice(), act: mb.selAct }
                if (mb.selAct === "custom") e.cmd = cmd.text.trim()
                l.push(e); mb.save(l); cmd.text = ""
            }
        }
        Text { font.family: Theme.mono; anchors.verticalCenter: parent.verticalCenter; color: Theme.textMute; font.pixelSize: Theme.px(11); width: mb.width - 200; wrapMode: Text.WordWrap
               text: Tr.t("прив'язана бічна кнопка перестає працювати як «назад» / «вперед» у браузері — прибери прив'язку, щоб повернути") }
    }
}
