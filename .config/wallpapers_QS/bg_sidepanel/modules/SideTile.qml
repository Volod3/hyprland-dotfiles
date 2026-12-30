import Quickshell
import Quickshell.Io
import QtQuick

// Плитка швидких налаштувань (sidepanel.json -> presets + секція tiles):
//   title, icon, sub,
//   align ("left" | "center") або center (true/false),
//   check / stateCmd, run / toggleCmd / cmd, rightRun / rightCmd,
//   showState, wide, requires, closeOnClick, alwaysActive (завжди підсвічена),
//   команда: рядок, масив [програма, арг...] або { "sh": ["рядок 1", "рядок 2"] },
//   кольори (опційно — якщо не задано, береться загальна тема):
//     color, hoverColor, activeColor, borderColor,
//     textColor, iconColor, subColor, onActiveColor
Item {
    id: tile

    required property var spec
    required property var theme

    signal closeRequested()

    property bool active: false                                  // стан з stateCmd
    // "alwaysActive": true — плитка завжди підсвічена, незалежно від стану
    readonly property bool alwaysActive: spec.alwaysActive === true
    readonly property bool lit: alwaysActive || active           // що реально показуємо
    property string sub: spec.sub !== undefined ? String(spec.sub) : ""
    property bool available: spec.requires === undefined

    readonly property bool centered: {
        if (spec.center !== undefined) return Boolean(spec.center)
        if (typeof spec.align === "string") return spec.align.trim().toLowerCase() === "center"
        return false
    }

    readonly property var checkSpec: spec.check !== undefined ? spec.check : spec.stateCmd
    readonly property var runSpec: spec.run !== undefined
        ? spec.run
        : (spec.toggleCmd !== undefined ? spec.toggleCmd : spec.cmd)
    readonly property var rightRunSpec: spec.rightRun !== undefined ? spec.rightRun : spec.rightCmd
    readonly property bool allowAutoState: spec.showState !== undefined
        ? Boolean(spec.showState)
        : (toCommand(checkSpec) !== null)

    // ---------- індивідуальні кольори плитки з fallback на тему ----------
    function liftColor(c) {
        const q = Qt.color(c)
        return Qt.rgba(
            Math.min(1, q.r + 0.08),
            Math.min(1, q.g + 0.08),
            Math.min(1, q.b + 0.08),
            Math.min(1, q.a + 0.06)
        )
    }

    readonly property color baseBg: spec.color ? Qt.color(spec.color) : tile.theme.tile
    readonly property color hoverBg: spec.hoverColor
        ? Qt.color(spec.hoverColor)
        : (spec.color ? liftColor(spec.color) : tile.theme.tileHover)
    readonly property color activeBg: spec.activeColor ? Qt.color(spec.activeColor) : tile.theme.accent
    readonly property color borderCol: spec.borderColor ? Qt.color(spec.borderColor) : tile.theme.border

    readonly property color activeFg: spec.onActiveColor ? Qt.color(spec.onActiveColor) : tile.theme.onAccent
    readonly property color titleFg: spec.textColor ? Qt.color(spec.textColor) : tile.theme.text
    readonly property color iconFg: spec.iconColor ? Qt.color(spec.iconColor) : titleFg
    readonly property color subFg: spec.subColor ? Qt.color(spec.subColor) : tile.theme.subtext

    visible: available
    height: 72

    function cap(s) { return s.length ? s.charAt(0).toUpperCase() + s.slice(1) : s }

    // Увага: spec приходить через модель Repeater-а, і JSON-масиви там стають Qt-списками,
    // для яких Array.isArray() == false. Тому перевіряємо «схожість на масив», а не isArray.
    function isList(v) { return v !== null && typeof v === "object" && typeof v.length === "number" }
    function toList(v) { return Array.prototype.slice.call(v) }

    function toCommand(cmdVal) {
        if (cmdVal === undefined || cmdVal === null) return null
        if (isList(cmdVal)) return cmdVal.length ? toList(cmdVal).map(String) : null
        if (typeof cmdVal === "object" && isList(cmdVal.sh)) cmdVal = toList(cmdVal.sh).join("\n")
        else if (typeof cmdVal === "object") return null
        const s = String(cmdVal).trim()
        if (!s.length) return null
        return ["sh", "-c", s]
    }

    function refresh() {
        const cmd = toCommand(checkSpec)
        if (!available || !cmd || stateProc.running) return
        stateProc.command = cmd
        stateProc.running = true
    }

    // чи є потрібна програма в системі
    Process {
        id: reqProc
        // назва програми передається аргументом, а не вклеюється в скрипт
        command: ["sh", "-c", "command -v \"$1\" >/dev/null 2>&1", "sh", String(tile.spec.requires)]
        running: tile.spec.requires !== undefined
        onExited: (exitCode, exitStatus) => {
            tile.available = (exitCode === 0)
            if (tile.available) tile.refresh()      // одразу показати стан, коли з'ясувалось, що програма є
        }
    }

    Component.onCompleted: refresh()                // стан плитки одразу після створення, а не через 2.5 с

    Process {
        id: stateProc
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = text.replace(/\r/g, "")
                const lines = raw.split("\n")
                const firstLine = (lines[0] || "").trim()

                let stateToken = firstLine
                let explicitSub = (lines[1] || "").trim()
                let fromToken = false     // підпис з першого рядка (стан на кшталт balanced -> Balanced)
                if (!explicitSub.length && firstLine.indexOf(",") >= 0) {
                    const commaIdx = firstLine.indexOf(",")
                    stateToken = firstLine.slice(0, commaIdx).trim()
                    explicitSub = firstLine.slice(commaIdx + 1).trim()
                    fromToken = true
                }

                const norm = stateToken.toLowerCase()
                if (norm === "on" || norm === "1" || norm === "true" || norm === "active" || norm === "yes") {
                    tile.active = true
                } else if (norm === "off" || norm === "0" || norm === "false" || norm === "inactive" || norm === "no") {
                    tile.active = false
                } else {
                    tile.active = norm.length > 0 && norm !== "balanced" && norm !== "off"
                    if (!explicitSub.length && stateToken.length > 0) {
                        explicitSub = stateToken
                        fromToken = true
                    }
                }

                if (explicitSub.length > 0) {
                    // назву Wi-Fi чи пристрою лишаємо як є (раніше «myWifi» ставало «MyWifi»)
                    tile.sub = fromToken ? tile.cap(explicitSub) : explicitSub
                } else if (tile.spec.sub !== undefined) {
                    tile.sub = String(tile.spec.sub)
                } else if (tile.allowAutoState) {
                    tile.sub = tile.active ? "On" : "Off"
                } else {
                    tile.sub = ""
                }
            }
        }
    }

    Timer {
        id: after
        interval: 600
        onTriggered: tile.refresh()
    }

    function runCmd(cmdVal) {
        const cmd = toCommand(cmdVal)
        if (!cmd) return
        Quickshell.execDetached(cmd)
    }

    // при наведенні плитка НЕ росте (крайні різались об край панелі) — рухається те, що всередині
    scale: ma.pressed ? 0.95 : 1
    Behavior on scale { NumberAnimation { duration: 340; easing.type: Easing.OutBack; easing.overshoot: 2 } }
    onLitChanged: pop.restart()
    SequentialAnimation { id: pop
        NumberAnimation { target: gl; property: "scale"; to: 1.3; duration: 110; easing.type: Easing.OutQuad }
        NumberAnimation { target: gl; property: "scale"; to: 1; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2.4 } }
    property bool live: true
    readonly property int st: Skin.style
    readonly property bool plain: spec.color !== undefined || spec.activeColor !== undefined      // власні кольори плитки з sidepanel.json
    readonly property color fg: !lit || st === 2 ? iconFg : activeFg                               // неон не заливається — текст лишається світлим

    Rectangle {
        visible: tile.plain
        anchors.fill: parent; radius: 22
        color: tile.lit ? tile.activeBg : (ma.containsMouse ? tile.hoverBg : tile.baseBg)
        Behavior on color { ColorAnimation { duration: 160 } }
    }
    Surf {
        visible: !tile.plain; anchors.fill: parent
        r: tile.st === 1 ? 24 : tile.st === 4 ? 14 : 22
        base: tile.baseBg; ink: tile.theme.text; checked: tile.lit; hot: ma.containsMouse; at: Qt.point(ma.mouseX, ma.mouseY); live: tile.live
        seed: 1 + Math.abs((tile.spec.title || "").length * 7 + (tile.spec.title || "a").charCodeAt(0) % 23)
    }
    Glass { visible: tile.plain || tile.st === 0 || tile.st === 3 || tile.st === 5; anchors.fill: parent; r: 22; rim: tile.lit ? 0.95 : 0.42; lens: 7 }

    // Nothing: як плитки швидких налаштувань телефона — значок угорі ліворуч, крапкова назва, підпис друкарським; червона крапка — увімкнено
    readonly property bool corner: st === 1
    Rectangle { visible: tile.corner; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 13; width: 6; height: 6; radius: 3
                color: tile.lit ? "#d71921" : "#3a3a3a"; Behavior on color { ColorAnimation { duration: 240 } } }
    Glyph {
        id: gl
        area: tile
        x: tile.corner ? 13 : tile.centered ? (tile.width - width) / 2 : 15
        y: tile.corner ? 9 : txt.y - height - 2
        text: tile.spec.icon || ""
        font.family: tile.theme.iconFont
        font.pixelSize: tile.corner ? 16 : 17
        color: tile.fg
        Behavior on color { ColorAnimation { duration: 200 } }
    }
    Column {
        id: txt
        x: tile.corner ? 14 : tile.centered ? 8 : 15
        width: tile.width - x - (tile.corner ? 10 : tile.centered ? 8 : 10)
        y: tile.corner ? tile.height - height - 8 : (tile.height + gl.height + 2 - height) / 2
        spacing: tile.corner ? -1 : 1
        Text {
            width: parent.width
            horizontalAlignment: tile.centered && !tile.corner ? Text.AlignHCenter : Text.AlignLeft
            text: Tr.t(tile.spec.title || "")
            elide: Text.ElideRight; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 9
            font.family: Skin.head; font.variableAxes: Skin.headAxes; font.pixelSize: Skin.hx(13); font.weight: Skin.headW
            color: !tile.lit || tile.st === 2 ? tile.titleFg : tile.activeFg
        }
        Text {
            width: parent.width
            visible: text.length > 0
            horizontalAlignment: tile.centered && !tile.corner ? Text.AlignHCenter : Text.AlignLeft
            readonly property string words: tile.sub.split(" · ").map(s => Tr.t(s)).join(" · ")
            text: tile.corner ? words.toUpperCase() : words
            elide: Text.ElideRight
            font.family: tile.theme.textFont
            font.pixelSize: tile.corner ? 9 : Skin.px(11)
            color: tile.lit ? (tile.st === 2 ? tile.titleFg : tile.activeFg) : tile.subFg
            opacity: tile.lit ? 0.80 : 1.0
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: (m) => {
            if (m.button === Qt.RightButton) {
                if (tile.rightRunSpec) {
                    tile.runCmd(tile.rightRunSpec)
                    if (tile.spec.closeOnClick !== false) tile.closeRequested()
                }
                return
            }
            if (!tile.runSpec) return
            tile.runCmd(tile.runSpec)
            if (tile.spec.closeOnClick === true) tile.closeRequested()
            else after.restart()
        }
    }
}