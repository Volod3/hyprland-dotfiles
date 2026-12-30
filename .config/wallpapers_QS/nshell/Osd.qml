import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Спливаючі віконця на дії (OSD, як у KDE Plasma): гучність, мікрофон, яскравість, підсвітка клавіатури,
//  зарядка підключена/відключена, флешку підключено/від'єднано/можна витягати, розкладка клавіатури.
//  Самі стежать за: зарядкою (udev), флешками (tools/devices watch), розкладкою (Hyprland), підсвіткою (sysfs).
//  Ззовні (tools/osdctl, tools/devices):
//    qs -p ~/.config/wallpapers_QS/nshell/shell.qml ipc call osd level  volume 45 0      (тип, %, вимкнено 0/1)
//    ... ipc call osd event    usb "Флешку підключено" "Kingston · 32 ГБ"
//    ... ipc call osd progress usb "Дописую дані" 42 "залишилось 120 МБ"
// ═══════════════════════════════════════════════════════════════════
Scope {
    id: root

    readonly property color cBg: S.a(S.bg, 1)
    readonly property color cBorder: S.line
    readonly property color cAccent: S.accent
    readonly property color cPink: S.accent2
    readonly property color cText: S.text
    readonly property color cSub: S.sub
    readonly property color cWarn: S.warn
    readonly property color cGood: S.good
    readonly property string iconFont: S.icon

    property bool shown: false
    property string icon: ""
    property color iconColor: cAccent
    property string title: ""
    property string sub: ""
    property real value: -1          // 0..1 — смужка; -1 — без смужки
    property bool muted: false
    property int bump: 0             // лічильник для «підстрибування» при новій події

    function show(ic, col, ti, su, val, mut, ms) {
        root.icon = ic; root.iconColor = col; root.title = ti; root.sub = su
        root.value = val; root.muted = !!mut
        root.bump++
        root.shown = true
        hideT.interval = ms || 1800
        hideT.restart()
    }
    Timer { id: hideT; onTriggered: root.shown = false }

    // звуки інтерфейсу (tools/sfx — під поточну тему)
    function sfx(ev) { if (ev) Quickshell.execDetached([Quickshell.env("HOME") + "/.config/wallpapers_QS/tools/sfx", ev]) }
    function eventSfx(kind, title) {
        if (kind === "error") return "error"
        if (kind === "game") return title === Tr.t("Ігровий режим вимкнено") ? "game-off" : "game-on"
        if (kind === "ac") return "plug"
        if (kind === "usb") return "usb-in"
        if (kind === "usb-off") return "usb-out"
        if (kind === "usb-ok" || kind === "battery" || kind === "eco" || kind === "info") return "notify"
        return ""
    }

    function levelIcon(kind, v, m) {
        if (kind === "volume") return m || v <= 0 ? "󰝟" : v < 34 ? "󰕿" : v < 67 ? "󰖀" : "󰕾"
        if (kind === "mic") return m ? "󰍭" : "󰍬"
        if (kind === "brightness") return v < 34 ? "󰃞" : v < 67 ? "󰃟" : "󰃠"
        if (kind === "kbd") return v <= 0 ? "󰌌" : "󰌌"
        return "󰋽"
    }
    readonly property var levelTitle: ({ volume: Tr.t("Гучність"), mic: Tr.t("Мікрофон"), brightness: Tr.t("Яскравість"), kbd: Tr.t("Підсвітка клавіатури") })
    readonly property var eventIcon: ({ usb: "󱊞", "usb-off": "󱊟", "usb-ok": "󰕓", ac: "󰚥", battery: "󰁹", layout: "󰌌",
                                        error: "󰀦", game: "󰊴", touchpad: "󰍽", "touchpad-off": "󰍾", airplane: "󰀝", eco: "󰌪", info: "󰋽", dnd: "󰂛" })

    IpcHandler {
        target: "osd"
        function level(kind: string, percent: int, muted: int): void {
            const p = Math.max(0, Math.min(100, percent))
            root.show(root.levelIcon(kind, p, muted), muted ? root.cSub : root.cAccent, root.levelTitle[kind] || kind,
                      muted ? Tr.t("вимкнено") : p + "%", p / 100, muted, 1500)
            Sh.glyphLevel(muted ? 0 : p / 100)
        }
        function event(kind: string, title: string, sub: string): void {
            root.sfx(root.eventSfx(kind, title))
            root.show(root.eventIcon[kind] || "󰋽", kind === "error" ? root.cWarn : (kind === "usb-ok" || kind === "ac") ? root.cGood : root.cAccent,
                      title, sub, -1, false, 3200)
        }
        function progress(kind: string, title: string, percent: int, sub: string): void {
            root.show(root.eventIcon[kind] || "󰋽", root.cAccent, title, sub, Math.max(0, Math.min(100, percent)) / 100, false, 2500)
        }
    }

    // ── зарядка підключена / відключена ──
    property int acOnline: -1

    Process {
        id: batP
        command: ["python3", "-c", "import glob,json,os; p=os.path.expanduser('~/.config/hypr/user-settings.json'); d=json.load(open(p)) if os.path.exists(p) else {}; bats=sorted(glob.glob('/sys/class/power_supply/BAT*/capacity')); print(open(bats[0]).read().strip() if (d.get('notify.battery_osd', False) and bats) else '')"]
        stdout: StdioCollector {
            onStreamFinished: {
                const pct = text.trim()
                if (!pct) return
                const on = root.acOnline === 1
                root.sfx(on ? "plug" : "unplug")
                root.show(on ? "󰂄" : "󰁹", on ? root.cGood : root.cAccent, on ? Tr.t("Зарядку підключено") : Tr.t("Зарядку відключено"),
                          Tr.t("батарея ") + pct + "%", -1, false, 2600)
            }
        }
    }

    // ── підсвітка клавіатури (змінюється й клавішами Fn самим ноутбуком) ──
    property string kbdPath: ""
    property int kbdMax: 0
    property int kbdLast: -1
    Process {
        running: true
        command: ["sh", "-c", "for d in /sys/class/leds/*kbd_backlight*; do [ -e $d/brightness ] && echo $d $(cat $d/max_brightness) && break; done"]
        stdout: StdioCollector { onStreamFinished: { const p = text.trim().split(" "); if (p.length === 2) { root.kbdPath = p[0]; root.kbdMax = Number(p[1]) } } }
    }

    // sysfs про зміну не повідомляє — читаємо файл раз на секунду (без запуску процесів)
    FileView {
        id: kbF
        path: root.kbdPath.length ? root.kbdPath + "/brightness" : ""
        blockLoading: true; printErrors: false
        onLoaded: {
            const k = Number(text())
            if (isNaN(k) || root.kbdMax <= 0) return
            if (root.kbdLast !== -1 && k !== root.kbdLast && Sh.active !== "dash")      // у бічній панелі повзунок і так на очах
                root.show("󰌌", k > 0 ? S.accent : S.sub, Tr.t("Підсвітка клавіатури"), "", k / root.kbdMax, k === 0, 1500)
            root.kbdLast = k
        }
    }
    Timer { interval: Stat.profile === "power-saver" ? 4000 : 1000; running: root.kbdPath.length > 0; repeat: true; onTriggered: kbF.reload() }
    Connections { target: Stat; function onAcChanged() { root.acOnline = Stat.ac ? 1 : 0; batP.running = true } }

    // ── флешки ──
    function usbCheck() { usbP.running = true }
    Component.onCompleted: usbCheck()
    Process { id: usbP; command: [S.tools + "/devices", "waybar"]; stdout: StdioCollector { onStreamFinished: { try { Sh.usb = !!JSON.parse(text).text } catch (e) {} } } }
    Process {
        running: true
        command: [Quickshell.env("HOME") + "/.config/wallpapers_QS/tools/devices", "watch"]
        stdout: SplitParser {
            onRead: (line) => {
                let e = null
                try { e = JSON.parse(line) } catch (x) { return }
                root.usbCheck()
                if (e.ev.startsWith("gadget")) {               // миша, телефон, плата, навушники — теж як у KDE
                    const on = e.ev === "gadget-added"
                    root.sfx(on ? "usb-in" : "usb-out")
                    root.show(({ phone: "󰄜", audio: "󰋋", input: "󰍽", serial: "󰘚" })[e.kind] || "󰕓", on ? root.cAccent : root.cSub, (on ? Tr.t("Підключено «") : Tr.t("Від'єднано «")) + e.label + Tr.t("»"), e.more > 0 ? Tr.t("і ще ") + e.more : "", -1, false, 2600)
                    return
                }
                if (e.ev === "added") root.sfx("usb-in")
                if (e.ev === "removed") root.sfx("usb-out")
                if (e.ev === "added") root.show("󱊞", root.cAccent, Tr.t("Підключено «") + e.label + Tr.t("»"), e.size + Tr.t(" · меню — у панелі вгорі"), -1, false, 3500)
                else if (e.ev === "removed") root.show("󱊟", root.cSub, Tr.t("Від'єднано «") + e.label + Tr.t("»"), "", -1, false, 2200)
            }
        }
    }

    // ── Bluetooth: підключення чути й видно так само ──
    property var btSeen: null
    property bool btCalm: true
    Timer { interval: 6000; running: true; onTriggered: root.btCalm = false }          // на старті — мовчки
    Connections { target: Stat; function onBtDevChanged() {
        const d = Stat.btDev, on = !!d, n = d ? d.name || d.deviceName : root.btSeen
        if (root.btCalm || on === !!root.btSeen) { root.btSeen = on ? n : null; return }
        root.btSeen = on ? n : null
        root.sfx(on ? "usb-in" : "usb-out")
        root.show(on ? "󰂱" : "󰂯", on ? root.cAccent : root.cSub, (on ? Tr.t("Підключено «") : Tr.t("Від'єднано «")) + n + Tr.t("»"), "", -1, false, 2600)
    } }

    // ── розкладка клавіатури ──
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (ev.name !== "activelayout") return
            const parts = String(ev.data).split(",")
            const lay = parts.slice(1).join(",")
            const short = ({ "Ukrainian": "UA", "English (US)": "US", "English (UK)": "EN", "Russian": "RU", "Polish": "PL", "German": "DE" })[lay] || lay.slice(0, 2).toUpperCase()
            root.show("󰌌", root.cAccent, ({ UA: Tr.t("Українська"), US: "English", EN: "English", PL: "Polski", DE: "Deutsch" })[short] || lay, short, -1, false, 1100)
        }
    }

    // ═════════════ саме віконце ═════════════
    LazyLoader {
        active: root.shown || osdHold.running
        PanelWindow {
            color: "transparent"
            screen: Sh.screen
            anchors { bottom: true }
            margins { bottom: 90 }
            implicitWidth: 380; implicitHeight: 72
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "glass"
            mask: Region {}
            Rectangle {
                id: card
                anchors.horizontalCenter: parent.horizontalCenter
                property bool up: false
                readonly property bool dots: S.themeId === "nothing"
                scale: on ? 1 : 0.8
                Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                readonly property bool on: up && root.shown
                y: on ? 6 : 22
                width: root.value >= 0 ? 340 : Math.min(376, Math.max(190, info.x + info.implicitWidth + 28)); height: 58; radius: 29
                color: "transparent"
                Backdrop { id: bd; screen: Sh.screen; active: true; onReadyChanged: if (ready) card.up = true }
                Liquid { backdrop: bd; tint: S.liquid; glow: S.a(S.accent, 0.35); band: 16; bend: 34; at: Qt.point((bd.size.width - 380) / 2 + card.x, bd.size.height - 90 - 72 + 6) }
                opacity: on ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: S.fast } }
                Behavior on width { enabled: card.on; NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
                Behavior on y { NumberAnimation { duration: S.mid; easing.type: Easing.OutQuint } }
                Rectangle { x: 8; y: 8; width: 42; height: 42; radius: 21; color: S.card
                            Ic { id: oi; anchors.centerIn: parent; text: root.icon; font.pixelSize: 19; color: root.iconColor
                                 Connections { target: root; function onBumpChanged() { pop.restart() } }
                                 SequentialAnimation { id: pop
                                     NumberAnimation { target: oi; property: "scale"; to: 1.28; duration: 90; easing.type: Easing.OutQuad }
                                     NumberAnimation { target: oi; property: "scale"; to: 1; duration: 340; easing.type: Easing.OutBack; easing.overshoot: 2.4 } } } }
                Column {
                    id: info; visible: root.value < 0; x: 62; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                    T { text: root.title; font.weight: Font.DemiBold; font.pixelSize: S.px(14); width: Math.min(implicitWidth, 290) }
                    T { visible: text !== ""; text: root.sub; color: S.sub; font.pixelSize: S.px(11); width: Math.min(implicitWidth, 290) }
                }
                Level { visible: root.value >= 0 && !card.dots; x: 64; anchors.verticalCenter: parent.verticalCenter; value: Math.max(0, root.value); muted: root.muted }
                Row {                               // тема Nothing: рівень — двадцять діодів, останній червоний
                    visible: root.value >= 0 && card.dots; x: 64; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                    Repeater { model: card.dots ? 20 : 0
                        Rectangle { required property int index
                            readonly property real v: Math.max(0, Math.min(1, root.value * 20 - index))
                            width: 7; height: 7; radius: 3.5; anchors.verticalCenter: parent.verticalCenter
                            color: index === 19 && v > 0.5 ? S.red : S.text; opacity: root.muted ? 0.16 : 0.16 + 0.84 * v; scale: 0.8 + 0.35 * v
                            Behavior on opacity { NumberAnimation { duration: 140 } }
                            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } } } }
                }
                Text { visible: root.value >= 0 && card.dots; anchors.right: parent.right; anchors.rightMargin: 22; height: parent.height; verticalAlignment: Text.AlignVCenter
                       text: Math.round(root.value * 100); color: root.muted ? S.sub : S.text; font.family: "Doto"; font.weight: Font.Black; font.pixelSize: 25 }
                Dot { visible: root.value >= 0 && !card.dots; anchors.right: parent.right; anchors.rightMargin: 20; height: parent.height; text: Math.round(root.value * 100) + "%"; font.pixelSize: S.hpx(22); color: root.muted ? S.sub : S.text }
            }
        }
    }
    Timer { id: osdHold; interval: 200 }
    onShownChanged: if (!shown) osdHold.restart()
}
