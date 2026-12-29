import Quickshell
import Quickshell.Io
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Підсвітка клавіатури — спільний компонент (бокова панель + «Налаштування» → «Клавіатура»).
//  • яскравість — смуга світла: горить вибраним кольором і сама показує ефект (дихання / веселка / пульс)
//  • ефекти й кольори (RGB — лише якщо ноутбук уміє); preview: true — ще й мініатюра клавіатури (лише в «Налаштуваннях»)
//  Працює на будь-якому ПК: якщо підсвітки немає — висота 0 (розділ ховається).
//  Яскравість — brightnessctl; RGB — /sys/class/leds/*kbd_backlight*/kbd_rgb_mode (asus-wmi; права дає power-perms.service).
// ═══════════════════════════════════════════════════════════════════
Item {
    id: kb
    property bool live: true          // панель закрита — перелив стоїть

    // кольори ззовні (у панелі — root.theme, у налаштуваннях — Theme)
    property color cAccent: "#8cc8ff"
    property color cText: "#e8ecf4"
    property color cSub: "#8f98ab"
    property color cTrack: Qt.rgba(1, 1, 1, 0.08)
    property color cHover: Qt.rgba(1, 1, 1, 0.12)
    property color cOnAccent: "#0e1420"
    property string font: ""
    property string iconFont: "JetBrainsMono Nerd Font"
    property bool showTitle: true
    property bool preview: false
    property var px: n => n                   // розмір тексту під шрифт теми: хто вставляє — передає Skin.px

    property string dev: ""
    property int maxB: 0
    property int cur: 0
    property bool rgb: false
    property int mode: 0
    property string rgbColor: "8cc8ff"
    readonly property bool present: dev.length > 0
    readonly property color lightColor: rgb ? ("#" + rgbColor) : "#f4f1ea"

    implicitHeight: present ? col.implicitHeight : 0
    height: implicitHeight
    visible: present

    function refresh() { if (!probe.running) probe.running = true }
    Component.onCompleted: refresh()

    Process {
        id: probe
        command: ["sh", "-c", "d=$(ls -d /sys/class/leds/*kbd_backlight* 2>/dev/null | head -n1); [ -n \"$d\" ] || exit 0; " +
                  "echo \"$(basename $d) $(cat $d/max_brightness) $(cat $d/brightness) $([ -e $d/kbd_rgb_mode ] && echo rgb || echo no)\"; " +
                  "cat \"$HOME/.cache/kbd-rgb.json\" 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                const p = (lines[0] || "").split(" ")
                if (p.length < 4) { kb.dev = ""; return }
                kb.dev = p[0]; kb.maxB = Number(p[1]); kb.cur = Number(p[2]); kb.rgb = p[3] === "rgb"
                try { const st = JSON.parse(lines.slice(1).join("\n")); kb.mode = st.mode; kb.rgbColor = st.color } catch (e) {}
            }
        }
    }
    // яскравість могли змінити клавішами Fn — підтягувати, поки видно
    Timer { interval: 1500; repeat: true; running: kb.visible && kb.present; onTriggered: kb.refresh() }

    function setLevel(n) {
        n = Math.max(0, Math.min(kb.maxB, n))
        kb.cur = n
        Quickshell.execDetached(["brightnessctl", "-q", "-d", kb.dev, "set", String(n)])
    }
    function applyRgb() {
        const c = kb.rgbColor
        const r = parseInt(c.slice(0, 2), 16), g = parseInt(c.slice(2, 4), 16), b = parseInt(c.slice(4, 6), 16)
        if (kb.cur === 0) kb.setLevel(Math.max(1, Math.round(kb.maxB / 2)))     // вибрав колір — значить, хоче світла
        // asus-wmi: «1 (зберегти в прошивці) режим R G B швидкість»
        Quickshell.execDetached(["sh", "-c", "echo '1 " + kb.mode + " " + r + " " + g + " " + b + " 1' > /sys/class/leds/" + kb.dev + "/kbd_rgb_mode; " +
            "printf '{\"mode\": %d, \"color\": \"%s\"}' " + kb.mode + " " + c + " > \"$HOME/.cache/kbd-rgb.json\""])
    }

    // фаза анімації мініатюри (0..1, по колу)
    property real phase: 0
    NumberAnimation on phase { from: 0; to: 1; duration: kb.mode === 3 ? 900 : 2600; loops: Animation.Infinite; running: kb.live && kb.mode !== 0 && kb.cur > 0 && kb.rgb && kb.visible && kb.present && kb.Window.window !== null && kb.Window.window.visible }      // у закритому вікні — стоїть

    Column {
        id: col
        width: parent.width
        spacing: 12

        // ── заголовок ──
        Item {
            visible: kb.showTitle
            width: parent.width; height: 22
            Row {
                spacing: 8
                anchors.verticalCenter: parent.verticalCenter
                Glyph { text: "󰌌"; font.family: kb.iconFont; font.pixelSize: 16; color: kb.cur > 0 ? kb.lightColor : kb.cSub
                       anchors.verticalCenter: parent.verticalCenter; Behavior on color { ColorAnimation { duration: 250 } } }
                Text { text: "Підсвітка клавіатури"; color: kb.cText; font.pixelSize: kb.px(13); font.family: kb.font; anchors.verticalCenter: parent.verticalCenter }
            }
            Text {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                text: kb.cur === 0 ? "вимкнено" : (kb.cur === kb.maxB ? "максимум" : kb.cur + " з " + kb.maxB)
                color: kb.cSub; font.pixelSize: kb.px(11); font.family: kb.font
            }
        }

        // ── жива мініатюра клавіатури ──
        Rectangle {
            id: kbdPrev
            visible: kb.preview
            width: parent.width
            height: 74
            radius: 14
            color: Qt.rgba(0, 0, 0, 0.35)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.06)
            clip: true

            // сяйво під клавішами
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.9; height: parent.height * 0.8; radius: height / 2
                color: kb.lightColor
                opacity: kb.cur === 0 ? 0 : 0.10 * kb.cur / Math.max(1, kb.maxB) * (kb.mode === 1 ? (0.4 + 0.6 * Math.abs(Math.sin(kb.phase * Math.PI))) : 1)
                Behavior on opacity { NumberAnimation { duration: 200 } }
            }
            Column {
                anchors.centerIn: parent
                spacing: 3
                Repeater {
                    model: [12, 12, 11, 7]
                    Row {
                        required property int index
                        required property int modelData
                        readonly property int rowI: index
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 3
                        Repeater {
                            model: modelData
                            Rectangle {
                                required property int index
                                readonly property real pos: (index + rowI * 0.5) / 13          // 0..1 зліва направо
                                readonly property real level: kb.cur / Math.max(1, kb.maxB)
                                readonly property real fx: kb.mode === 1 ? (0.35 + 0.65 * Math.abs(Math.sin(kb.phase * Math.PI)))       // дихання
                                                         : kb.mode === 3 ? (kb.phase < 0.18 ? 1 : 0.25)                                   // пульс
                                                         : 1
                                width: rowI === 3 && index === 3 ? 58 : 16
                                height: 13; radius: 3.5
                                color: kb.cur === 0 ? Qt.rgba(1, 1, 1, 0.07)
                                     : kb.rgb && kb.mode === 2 ? Qt.hsva((pos + kb.phase) % 1, 0.55, 1, 1)                                  // веселка хвилею
                                     : kb.lightColor
                                opacity: kb.cur === 0 ? 1 : (0.25 + 0.75 * level) * fx
                                Behavior on opacity { enabled: kb.mode === 0; NumberAnimation { duration: 220 } }
                                Behavior on color { enabled: kb.mode !== 2; ColorAnimation { duration: 250 } }
                            }
                        }
                    }
                }
            }
        }

        // ── яскравість: смуга світла з поділками ──
        Item {
            id: steps
            width: parent.width; height: 40
            readonly property real cell: (width - 44) / Math.max(1, kb.maxB)
            property real lv: kb.cur                                   // плавний рівень
            Behavior on lv { NumberAnimation { duration: 420; easing.type: Easing.OutQuint } }
            readonly property real fx: !kb.rgb ? 1 : kb.mode === 1 ? 0.45 + 0.55 * Math.pow(Math.sin(kb.phase * Math.PI), 2)
                                              : kb.mode === 3 ? 0.40 + 0.60 * Math.exp(-kb.phase * 5) : 1
            Rectangle {                                                // лампочка: вимкнути / повернути, як було
                id: bulb
                property int back: 1
                width: 40; height: 40; radius: 14
                readonly property bool on: kb.cur > 0
                color: on ? Qt.rgba(kb.lightColor.r, kb.lightColor.g, kb.lightColor.b, 0.22) : bm.containsMouse ? kb.cHover : kb.cTrack
                Behavior on color { ColorAnimation { duration: 260 } }
                scale: bm.pressed ? 0.9 : 1
                Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                Glyph { anchors.centerIn: parent; text: parent.on ? "󰌵" : "󰹏"; font.family: kb.iconFont; font.pixelSize: 18; color: parent.on ? kb.lightColor : kb.cSub }
                MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { if (kb.cur > 0) { bulb.back = kb.cur; kb.setLevel(0) } else kb.setLevel(Math.min(kb.maxB, bulb.back)) } }
            }
            Repeater {
                model: kb.maxB
                Rectangle {
                    id: seg
                    required property int index
                    readonly property real fill: Math.max(0, Math.min(1, steps.lv - index))      // 0…1 — наскільки ця поділка засвічена
                    readonly property bool first: index === 0
                    readonly property bool last: index === kb.maxB - 1
                    x: 48 + steps.cell * index; anchors.verticalCenter: parent.verticalCenter
                    width: steps.cell - 4; height: 40 - (sm.containsMouse && sm.at === index + 1 ? 0 : 6)
                    Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                    topLeftRadius: first ? 14 : 5; bottomLeftRadius: topLeftRadius; topRightRadius: last ? 14 : 5; bottomRightRadius: topRightRadius
                    color: kb.cTrack
                    Rectangle {
                        visible: seg.fill > 0
                        height: parent.height; width: Math.max(8, parent.width * seg.fill)
                        topLeftRadius: seg.topLeftRadius; bottomLeftRadius: topLeftRadius; topRightRadius: seg.topRightRadius; bottomRightRadius: topRightRadius
                        opacity: (0.45 + 0.5 * (seg.index + 1) / kb.maxB) * Math.min(1, seg.fill * 3) * steps.fx
                        color: kb.rgb && kb.mode === 2 ? Qt.hsva((seg.index / kb.maxB * 0.7 + kb.phase) % 1, 0.55, 1, 1) : kb.lightColor
                        Behavior on color { enabled: kb.mode !== 2; ColorAnimation { duration: 320 } }
                    }
                }
            }
            MouseArea {
                id: sm
                x: 44; width: parent.width - 44; height: parent.height; hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                readonly property int at: Math.max(1, Math.min(kb.maxB, Math.ceil((mouseX - 4) / steps.cell)))
                onPressed: m => kb.setLevel(at === kb.cur && at === 1 ? 0 : at)            // ще раз по першій поділці — вимкнути
                onPositionChanged: m => { if (pressed && m.x > -10) kb.setLevel(Math.max(0, Math.min(kb.maxB, Math.ceil((m.x - 4) / steps.cell)))) }
                onWheel: w => { if (!(w.modifiers & Qt.ControlModifier)) { w.accepted = false; return }   // без Ctrl — гортати
                                kb.setLevel(kb.cur + (w.angleDelta.y > 0 ? 1 : -1)) }
            }
        }

        // ── ефекти (RGB): підсвітка вибраного переїжджає ──
        Rectangle {
            visible: kb.rgb
            width: parent.width; height: 50; radius: 14
            color: kb.cTrack
            Rectangle {
                y: 3; height: parent.height - 6; width: (parent.width - 6) / 4; radius: 11
                x: 3 + width * kb.mode
                Behavior on x { SpringAnimation { spring: 4.2; damping: 0.42; epsilon: 0.2 } }
                color: Qt.rgba(kb.lightColor.r, kb.lightColor.g, kb.lightColor.b, 0.24)
                border.width: 1; border.color: Qt.rgba(kb.lightColor.r, kb.lightColor.g, kb.lightColor.b, 0.55)
                Behavior on color { ColorAnimation { duration: 320 } }
            }
            Row {
                x: 3; width: parent.width - 6; height: parent.height
                Repeater {
                    model: [ { m: 0, i: "󰝤", t: "Статично" }, { m: 1, i: "󰞍", t: "Дихання" }, { m: 2, i: "󰏘", t: "Веселка" }, { m: 3, i: "󱐋", t: "Пульс" } ]
                    Item {
                        id: ef
                        required property var modelData
                        readonly property bool on: kb.mode === modelData.m
                        width: parent.width / 4; height: parent.height
                        scale: em.pressed ? 0.93 : 1
                        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                        Column {
                            anchors.centerIn: parent
                            spacing: 2
                            Glyph { anchors.horizontalCenter: parent.horizontalCenter; area: ef; text: ef.modelData.i; font.family: kb.iconFont; font.pixelSize: 15
                                    color: ef.on ? kb.lightColor : em.containsMouse ? kb.cText : kb.cSub; Behavior on color { ColorAnimation { duration: 220 } } }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: ef.modelData.t; font.pixelSize: kb.px(10); font.family: kb.font
                                   color: ef.on || em.containsMouse ? kb.cText : kb.cSub; Behavior on color { ColorAnimation { duration: 220 } } }
                        }
                        MouseArea { id: em; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { kb.mode = ef.modelData.m; kb.applyRgb() } }
                    }
                }
            }
        }

        // ── кольори (RGB; у «Веселці» не потрібні — ховаються) ──
        Item {
            id: dots
            visible: kb.rgb && height > 0.5
            width: parent.width; height: kb.mode === 2 ? 0 : 34; opacity: kb.mode === 2 ? 0 : 1; clip: height < 34
            Behavior on height { NumberAnimation { duration: 340; easing.type: Easing.OutQuint } }
            Behavior on opacity { NumberAnimation { duration: 220 } }
            readonly property string mine: String(kb.cAccent).slice(-6)                          // колір теми
            readonly property var list: [mine].concat(["8cc8ff", "f2b8d4", "b48cff", "7ee0b8", "ffcf7a", "ff8a65", "ff5c7a", "ffffff"].filter(c => c !== mine))
            readonly property real step: Math.min(44, (width - 34) / Math.max(1, list.length - 1))
            readonly property real x0: (width - step * (list.length - 1)) / 2
            readonly property int at: list.indexOf(kb.rgbColor)
            Rectangle {                                          // кільце вибраного — переїжджає від кольору до кольору
                visible: dots.at >= 0
                width: 34; height: 34; radius: 17; x: dots.x0 + dots.step * Math.max(0, dots.at) - 17
                Behavior on x { SpringAnimation { spring: 4.2; damping: 0.42; epsilon: 0.2 } }
                color: "transparent"; border.width: 2; border.color: kb.lightColor; opacity: 0.7
                Behavior on border.color { ColorAnimation { duration: 320 } }
            }
            Repeater {
                model: dots.list
                Rectangle {
                    id: dot
                    required property string modelData
                    required property int index
                    readonly property bool on: kb.rgbColor === modelData
                    x: dots.x0 + dots.step * index - width / 2; anchors.verticalCenter: parent.verticalCenter
                    width: 24; height: 24; radius: 12; color: "#" + modelData
                    scale: cm.pressed ? 0.85 : cm.containsMouse && !on ? 1.14 : 1
                    Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
                    Glyph { anchors.centerIn: parent; text: dot.index === 0 ? "󰏘" : "󰄬"; font.family: kb.iconFont; font.pixelSize: 13; color: "#14161f"
                            opacity: dot.on || dot.index === 0 ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 200 } } }
                    MouseArea { id: cm; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { kb.rgbColor = dot.modelData; kb.applyRgb() } }
                }
            }
        }
    }
}
