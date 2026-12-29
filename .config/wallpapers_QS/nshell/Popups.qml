import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Вікна з waybar / бокової панелі: звук, мережа, Bluetooth, система.
//  Відкрити/закрити:  qs -p ~/.config/wallpapers_QS/bg_popups/shell.qml ipc call popup toggle audio|net|bt|sys
//  Закрити:           ... ipc call popup close      (або Esc / клік поза вікном)
//  Дані й дії — ./popctl (python).
//  УВАГА: у ShellRoot імена без «root.» у функціях не завжди знаходять властивості — пиши root.xxx.
// ═══════════════════════════════════════════════════════════════════
Scope {
    id: root

    property bool lastSide: false            // звук відкривається ліворуч (під своєю кнопкою); сторона тримається й під час закриття
    property string mode: ""                 // "" | "audio" | "net" | "bt" | "sys" | "power"
    readonly property bool open: mode !== ""
    property bool cardOn: false              // картка вже видна — запускати вступні анімації вмісту
    property string view: ""                 // що намальовано: тримається, поки вікно плавно зникає
    Timer { id: viewT; interval: 260; onTriggered: root.view = "" }
    readonly property string ctl: S.qs + "/bg_popups/popctl"

    // ── палітра: світле синє скло (під ним блюр Hyprland) ──
    readonly property color cBg: S.panel
    readonly property color cCard: S.card
    readonly property color cCardHover: S.cardHi
    readonly property color cBorder: S.line
    readonly property color cAccent: S.accent
    readonly property color cOnAccent: S.onAccent
    readonly property color cText: S.text
    readonly property color cSub: S.sub
    readonly property color cWarn: S.warn
    readonly property color cGood: S.good
    readonly property string iconFont: S.icon

    property var net: ({})
    property var bt: ({})
    property var sys: ({})
    property var audio: ({})
    property var dev: ({})                   // tools/devices list: знімні диски + змонтовані ФС
    readonly property string devCtl: Quickshell.env("HOME") + "/.config/wallpapers_QS/tools/devices"
    function human(n) {
        n = Number(n || 0)
        const u = ["Б", "КБ", "МБ", "ГБ", "ТБ"]; let i = 0
        while (n >= 1024 && i < u.length - 1) { n /= 1024; i++ }
        return (i < 2 || n >= 100 ? n.toFixed(0) : n.toFixed(1)) + " " + u[i]
    }
    function devRun(args, closeAfter) { Quickshell.execDetached([root.devCtl].concat(args)); soon.restart(); if (closeAfter) root.mode = "" }
    property string busy: ""
    property string status: ""
    property string pwFor: ""

    // швидкість мережі (з лічильників rx/tx)
    property real rxRate: 0
    property real txRate: 0
    property var lastNet: null

    property string lastClosed: ""
    property real lastClosedAt: 0

    // ── браузерні джерела (як у плеєрі шпалер): Chrome дає трек без обкладинки, plasma-browser-integration — з нею ──
    function normTitle(t) {
        return String(t || "").replace(/^\(\d+\)\s*/, "").replace(/\s+[-–—]\s+(YouTube|YouTube Music|SoundCloud|Spotify)$/i, "").trim().toLowerCase()
    }
    function sameTrack(a, b) {
        const x = root.normTitle(a.trackTitle), y = root.normTitle(b.trackTitle)
        return x.length > 0 && y.length > 0 && (x === y || x.indexOf(y) !== -1 || y.indexOf(x) !== -1)
    }
    function isPlasma(p) { return !!p && (p.dbusName || "").indexOf("plasma-browser-integration") !== -1 }
    function mediaPlayers() {
        const ps = Mpris.players.values
        const alive = ps.some(q => !root.isPlasma(q) && /chrom|firefox|brave|vivaldi|opera|edge|zen/.test(((q.dbusName || "") + " " + (q.identity || "")).toLowerCase()))
        return ps.filter(p => {
            if (root.isPlasma(p)) return alive                       // «висить» після закриття браузера
            return !ps.some(q => q !== p && root.isPlasma(q) && alive && root.sameTrack(p, q))   // дубль трека з plasma
        })
    }
    function artOf(p) {
        if (!p) return ""
        if (p.trackArtUrl) return p.trackArtUrl
        const ps = Mpris.players.values
        for (let i = 0; i < ps.length; i++)
            if (ps[i] !== p && ps[i].trackArtUrl && root.sameTrack(p, ps[i])) return ps[i].trackArtUrl
        return ""
    }

    IpcHandler {
        target: "popup"
        function toggle(name: string): void {
            if (root.mode === name) { root.mode = ""; return }
            if (root.lastClosed === name && Date.now() - root.lastClosedAt < 350) return
            root.mode = name
        }
        function close(): void { root.mode = "" }
        function open(name: string): void { root.mode = name }      // відкрити (не перемикати) — напр. меню флешок при підключенні
    }

    Connections { target: Sh
        function onOpened(who) { if (who !== "popup") root.mode = "" }
        function onPopup(name) { if (root.mode === name) root.mode = ""; else if (!(root.lastClosed === name && Date.now() - root.lastClosedAt < 350)) root.mode = name }
        function onActiveChanged() { if (Sh.active !== "") root.mode = "" }
    }

    onModeChanged: {
        if (root.mode !== "") { viewT.stop(); root.view = root.mode } else viewT.restart()
        if (root.mode !== "") root.lastSide = root.mode === "audio"
        if (root.mode !== "") { Sh.opened("popup"); Sh.close() }
        if (root.mode === "") Sh.hiddenAt = Date.now()
        root.confirm = ""
        root.status = ""
        root.pwFor = ""
        root.lastNet = null
        if (root.mode !== "") root.refresh()
    }

    function refresh() {
        if (root.mode === "net" && !netP.running) netP.running = true
        if (root.mode === "bt" && !btP.running) btP.running = true
        if (root.mode === "sys" && !sysP.running) sysP.running = true
        if (root.mode === "audio" && !audP.running) audP.running = true
        if ((root.mode === "dev" || root.mode === "sys") && !devP.running) devP.running = true
    }

    function act(key, args) {
        if (actP.running) return
        root.busy = key
        root.status = ""
        actP.command = [root.ctl].concat(args)
        actP.running = true
    }
    // швидкі дії без очікування (гучність, вибір пристрою)
    function fire(args) { Quickshell.execDetached([root.ctl].concat(args)); soon.restart() }
    Timer { id: soon; interval: 350; onTriggered: root.refresh() }
    function fmtMB(v) { return v >= 100 ? Math.round(v) + "" : v >= 10 ? v.toFixed(0) : v.toFixed(1) }   // МБ/с коротко

    function sh(cmd) { Quickshell.execDetached(["setsid", "-f", "sh", "-c", cmd]); root.mode = "" }

    // рядок за номером; коли список щойно вкоротився — останній, щоб зникаючий рядок не лишився без даних
    function at(l, i) { return l[i] || l[l.length - 1] || ({}) }
    // нові дані — лише якщо справді щось змінилось: інакше всі рядки перераховувались щодві секунди даремно
    property var seen: ({})
    function fresh(k, t) { if (seen[k] === t) return false; seen[k] = t; return true }
    function parse(t) {
        if (!t || !String(t).trim().length) return null          // порожня відповідь (диск саме перепідключався тощо) — не помилка
        try { return JSON.parse(t) } catch (e) { console.warn("[popups] JSON: " + e); return null }
    }

    function onNet(j) {
        const e = (j.ethernet || []).find(x => x.connected)
        if (e && root.lastNet && e.rx !== undefined) {
            const dt = (Date.now() - root.lastNet.t) / 1000
            if (dt > 0.3) {
                root.rxRate = Math.max(0, (e.rx - root.lastNet.rx) / dt)
                root.txRate = Math.max(0, (e.tx - root.lastNet.tx) / dt)
            }
        }
        if (e) root.lastNet = { rx: e.rx, tx: e.tx, t: Date.now() }
        root.net = j
    }
    function fmtRate(b) {
        if (b > 1048576) return (b / 1048576).toFixed(1) + " МБ/с"
        if (b > 1024) return (b / 1024).toFixed(0) + " КБ/с"
        return Math.round(b) + " Б/с"
    }

    // перше відкриття — вже з даними (без «дозавантаження» і стрибків висоти)
    Timer { interval: 2500; running: true; onTriggered: { netP.running = true; btP.running = true; audP.running = true; sysP.running = true; devP.running = true } }
    Process { id: netP; command: [root.ctl, "net"]; stdout: StdioCollector { onStreamFinished: { const j = root.parse(text); if (j) root.onNet(j) } } }
    Process { id: btP;  command: [root.ctl, "bt"];  stdout: StdioCollector { onStreamFinished: { if (!root.fresh("bt", text)) return; const j = root.parse(text); if (j) root.bt = j } } }
    // вибраний режим живлення показуємо одразу (перемикання в «Економію» триває кілька секунд —
    // раніше кнопка «поверталась» на старий режим, поки не прийде наступне опитування)
    property string wantProfile: ""
    property double wantT: 0
    function pickProfile(id) {
        root.wantProfile = id; root.wantT = Date.now()
        root.sys = Object.assign({}, root.sys, { profile: id })
        Quickshell.execDetached([root.ctl, "profile", id])     // не через act(): той ігнорує клік, поки йде попередня дія
    }
    Process { id: sysP; command: [root.ctl, "sys"]; stdout: StdioCollector { onStreamFinished: {
        const j = root.parse(text)
        if (!j) return
        if (root.wantProfile && j.profile !== root.wantProfile && Date.now() - root.wantT < 8000) j.profile = root.wantProfile
        else root.wantProfile = ""
        root.sys = j } } }
    Process { id: devP; command: [root.devCtl, "list"]; stdout: StdioCollector { onStreamFinished: { if (!root.fresh("dev", text)) return; const j = root.parse(text); if (j) root.dev = j } } }
    Process { id: audP; command: [root.ctl, "audio"]; stdout: StdioCollector { onStreamFinished: { if (!root.fresh("audio", text)) return; const j = root.parse(text); if (j) root.audio = j } } }
    Process {
        id: actP
        stdout: StdioCollector {
            onStreamFinished: {
                const j = root.parse(text)
                if (j && !j.ok) root.status = j.msg || "Не вдалося"
                root.busy = ""
                root.refresh()
            }
        }
    }

    // хвилька cava для вікна звуку (працює лише поки вікно відкрите)
    property var cavaVals: []
    Process {
        id: cavaP
        running: root.mode === "audio"
        command: ["sh", "-c",
            'f="${XDG_RUNTIME_DIR:-/tmp}/popups-cava.conf"; printf "[general]\\nbars = 36\\nframerate = 40\\nsleep_timer = 2\\n[input]\\nmethod = pulse\\nsource = auto\\n[smoothing]\\nnoise_reduction = 70\\n[output]\\nmethod = raw\\nraw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 100\\nbar_delimiter = 59\\nframe_delimiter = 10\\n" > "$f"; exec cava -p "$f"']
        stdout: SplitParser { onRead: (data) => root.cavaVals = data.split(";").filter(x => x.length).map(Number) }
    }

    Timer {
        interval: root.mode === "dev" ? 1000 : root.mode === "audio" ? 1500 : (root.mode === "sys" ? 2000 : 2500)
        repeat: true
        running: root.open
        onTriggered: root.refresh()
    }

    function screenNow() {
        if (Sh.only) return Sh.screen
        const m = Hyprland.focusedMonitor
        for (let i = 0; i < Quickshell.screens.length; i++)
            if (m && Quickshell.screens[i].name === m.name) return Quickshell.screens[i]
        return Quickshell.screens[0]
    }

    // ── меню живлення: що чекає підтвердження (другого натискання) ──
    property string confirm: ""
    Timer { id: confirmReset; interval: 3500; onTriggered: root.confirm = "" }
    readonly property string lockCmd: "~/.config/wallpapers_QS/tools/lock"
    readonly property var powerItems: [
        { id: "lock",     icon: "󰌾", text: "Заблокувати",   key: "L", danger: false, cmd: "sleep 0.3; " + lockCmd },
        { id: "sleep",    icon: "󰤄", text: "Сон",           key: "S", danger: false, cmd: "systemctl suspend" },
        { id: "logout",   icon: "󰍃", text: "Вийти",         key: "E", danger: true,  cmd: "hyprctl dispatch 'hl.dsp.exit()'" },
        { id: "reboot",   icon: "󰜉", text: "Перезапустити", key: "R", danger: true,  cmd: "systemctl reboot" },
        { id: "poweroff", icon: "󰐥", text: "Вимкнути",      key: "P", danger: true,  cmd: "systemctl poweroff" }
    ]
    function power(it) {
        if (it.danger && root.confirm !== it.id) { root.confirm = it.id; confirmReset.restart(); return }
        root.sh(it.cmd)
    }

    Binding { target: Sh; property: "popupMode"; value: root.mode }

    // ════════════════════ компоненти ════════════════════
    component Icon: Ic { font.pixelSize: S.px(18); color: root.cText }
    component Label: Text {
        font.family: S.sans
        color: root.cText
        font.pixelSize: S.px(13)
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
        font.features: ({ "tnum": 1 })          // цифри однакової ширини — рядки не смикаються
    }
    component Flow1: Item {                  // стрілка завантаження «дихає», поки йде трафік
        id: fl
        property bool on: false
        property real dist: 3
        property Translate tr: Translate {}
        Component.onCompleted: parent.transform = [tr]
        SequentialAnimation { running: fl.on; loops: Animation.Infinite; onStopped: fl.tr.y = 0
            NumberAnimation { target: fl.tr; property: "y"; from: -fl.dist; to: fl.dist; duration: 520; easing.type: Easing.InOutSine }
            NumberAnimation { target: fl.tr; property: "y"; from: fl.dist; to: -fl.dist; duration: 520; easing.type: Easing.InOutSine } }
    }
    component SectionTitle: Label { font.pixelSize: S.px(11); font.weight: Font.DemiBold; color: root.cSub; font.letterSpacing: 1; topPadding: 2 }

    component Switch: Rectangle {
        id: sw
        property bool on: false
        property bool allowed: true
        signal toggled()
        width: 44; height: 24; radius: 12
        opacity: allowed ? 1 : 0.4
        color: on ? root.cAccent : Qt.rgba(1, 1, 1, 0.14)
        Behavior on color { ColorAnimation { duration: 180 } }
        scale: swm.pressed ? 0.92 : 1
        Behavior on scale { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.003 } }
        Glass { rim: 0.5; lens: 4 }
        Rectangle {
            height: 18; radius: 9; y: 3
            property real x1: sw.on ? sw.width - 21 : 3              // краї біжать з різною швидкістю — кулька тягнеться, як крапля
            property real x2: sw.on ? sw.width - 3 : 21
            Behavior on x1 { NumberAnimation { duration: sw.on ? 420 : 200; easing.type: Easing.OutQuint } }
            Behavior on x2 { NumberAnimation { duration: sw.on ? 200 : 420; easing.type: Easing.OutQuint } }
            x: x1; width: Math.max(14, x2 - x1)
            color: sw.on ? root.cOnAccent : root.cText
        }
        MouseArea { id: swm; anchors.fill: parent; enabled: sw.allowed; cursorShape: Qt.PointingHandCursor; onClicked: sw.toggled() }
    }

    component Btn: Rectangle {
        id: b
        property string text: ""
        property string icon: ""
        property bool primary: false
        property bool danger: false
        property bool active: false
        property bool spin: false                // іконка крутиться (йде пошук)
        signal clicked()
        implicitWidth: row.implicitWidth + 24
        height: 32; radius: 11
        color: primary || active ? root.cAccent : (ma.containsMouse ? root.cCardHover : root.cCard)
        border.width: 0
        border.color: root.cBorder
        scale: ma.pressed ? 0.93 : ma.containsMouse ? 1.03 : 1
        Behavior on scale { SpringAnimation { spring: 5; damping: 0.26; epsilon: 0.003 } }
        Behavior on color { ColorAnimation { duration: 150 } }
        Glass { rim: b.primary || b.active ? 0.8 : 0.38; lens: 4 }
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 6
            Icon { id: bic; visible: b.icon.length > 0; anchors.verticalCenter: parent.verticalCenter; text: b.icon; font.pixelSize: 14
                   // іконка оживає під курсором: шестерня провертається, решта — пружинить; зміна значка — «поп»
                   rotation: b.spin ? spinA.v : ma.containsMouse && b.icon === "󰒓" ? 90 : 0
                   Behavior on rotation { enabled: !b.spin; NumberAnimation { duration: 520; easing.type: Easing.OutBack } }
                   property real pop: 1; scale: pop * (ma.containsMouse ? 1.16 : 1)
                   Behavior on scale { enabled: !bpop.running; SpringAnimation { spring: 5; damping: 0.24; epsilon: 0.004 } }
                   NumberAnimation { id: bpop; target: bic; property: "pop"; from: 0.5; to: 1; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 2.4 }
                   onTextChanged: bpop.restart()
                   NumberAnimation { id: spinA; property real v: 0; target: spinA; property: "v"; running: b.spin; loops: Animation.Infinite; from: 0; to: 360; duration: 1100 }
                   color: b.primary || b.active ? root.cOnAccent : (b.danger ? root.cWarn : root.cText) }
            Label { visible: b.text.length > 0; anchors.verticalCenter: parent.verticalCenter; text: b.text; font.pixelSize: S.px(12); font.weight: Font.DemiBold; color: b.primary || b.active ? root.cOnAccent : (b.danger ? root.cWarn : root.cText) }
        }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
        // підказка: що робить кнопка (з'являється, якщо потримати мишу ~0,4 с)
        property string hint: ""
        Timer { id: tipT; interval: 400; running: ma.containsMouse && b.hint.length > 0 }
        Rectangle {
            id: tip
            visible: ma.containsMouse && b.hint.length > 0 && !tipT.running
            z: 100
            anchors.bottom: parent.top; anchors.bottomMargin: 6
            // не вилазити за краї вікна: по можливості — під правим краєм кнопки, інакше зсунути всередину
            x: {
                if (!tip.visible) return b.width - tip.width
                const gx = b.mapToItem(null, 0, 0).x
                const W = b.Window.width > 0 ? b.Window.width : 10000
                return Math.max(8 - gx, Math.min(W - 8 - gx - tip.width, b.width - tip.width))
            }
            width: Math.min(260, tipTxt.implicitWidth + 18); height: tipTxt.implicitHeight + 10
            radius: 12
            color: S.a(S.bg, 0.97)
            Glass { rim: 0.6; lens: 5 }
            Text { font.family: S.sans; id: tipTxt; x: 9; y: 5; width: Math.min(242, implicitWidth); text: b.hint; wrapMode: Text.WordWrap
                   color: root.cText; font.pixelSize: S.px(11) }
        }
    }

    component ItemRow: Rectangle {
        id: ir
        property string icon: ""
        property string title: ""
        property string sub: ""
        property string sub2: ""          // другий рядок (заряд, сигнал…) — щоб нічого не обрізалось
        property bool buttonsBelow: false // кнопки окремим рядком знизу (тоді текст на всю ширину)
        property int battery: -1          // заряд пристрою (навушники, миша…) — значок справа
        property bool highlight: false
        property alias trailing: trail.data
        signal clicked()
        width: parent ? parent.width : 300
        height: (sub2.length ? 64 : 52) + (buttonsBelow ? 38 : 0); radius: 18
        color: highlight ? S.a(S.accent, 0.20) : (ma2.containsMouse ? root.cCardHover : "transparent")
        Glass { rim: 0.42; lens: 6; opacity: ir.highlight ? 1 : 0; visible: opacity > 0; Behavior on opacity { NumberAnimation { duration: 200 } } }
        Behavior on color { ColorAnimation { duration: 150 } }
        MouseArea { id: ma2; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ir.clicked() }
        Rectangle {
            x: 8; y: ir.buttonsBelow ? 10 : (parent.height - height) / 2
            width: 36; height: 36; radius: 11
            color: ir.highlight ? root.cAccent : root.cCard
            Behavior on color { ColorAnimation { duration: 180 } }
            scale: ma2.pressed ? 0.9 : ma2.containsMouse ? 1.08 : 1
            Behavior on scale { SpringAnimation { spring: 5; damping: 0.26; epsilon: 0.004 } }
            Icon { anchors.centerIn: parent; text: ir.icon; color: ir.highlight ? root.cOnAccent : root.cText; font.pixelSize: 17 }
        }
        Column {
            x: 54 + (ma2.containsMouse ? 3 : 0)
            Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
            y: ir.buttonsBelow ? 9 : (parent.height - height) / 2
            width: parent.width - 57 - (ir.buttonsBelow ? 12 : trail.width + 12)
            spacing: 1
            Label { width: parent.width - (ir.battery >= 0 ? 86 : 0); text: ir.title; font.weight: Font.DemiBold }
            Label { width: parent.width; text: ir.sub; visible: text.length > 0; font.pixelSize: S.px(11); color: root.cSub }
            Label { width: parent.width; text: ir.sub2; visible: text.length > 0; font.pixelSize: S.px(11); color: root.cSub }
        }
        // ── заряд пристрою: батарейка з рівнем + відсоток, праворуч угорі ──
        Rectangle {
            visible: ir.battery >= 0
            anchors.right: parent.right; anchors.rightMargin: 10
            y: ir.buttonsBelow ? 12 : (parent.height - height) / 2
            height: 24; radius: 12
            width: batRow.implicitWidth + 16
            readonly property color lvl: ir.battery <= 15 ? root.cWarn : ir.battery <= 35 ? "#ffd38a" : S.good
            color: S.a(lvl, 0.14)
            Glass { rim: 0.4; lens: 4 }
            Row {
                id: batRow
                anchors.centerIn: parent
                spacing: 6
                Item {        // батарейка: корпус + «пипка» + заповнення за рівнем
                    width: 22; height: 11; anchors.verticalCenter: parent.verticalCenter
                    Rectangle { width: 19; height: 11; radius: 3; color: "transparent"; border.width: 1.5; border.color: parent.parent.parent.lvl }
                    Rectangle { x: 19.5; y: 3.5; width: 2.5; height: 4; radius: 1; color: parent.parent.parent.lvl }
                    Rectangle {
                        x: 2.5; y: 2.5; height: 6; radius: 1.5
                        width: Math.max(1.5, 14 * Math.max(0, Math.min(100, ir.battery)) / 100)
                        color: parent.parent.parent.lvl
                        Behavior on width { NumberAnimation { duration: 300 } }
                    }
                }
                Label { text: ir.battery + "%"; font.pixelSize: S.px(12); font.weight: Font.DemiBold; color: parent.parent.lvl; anchors.verticalCenter: parent.verticalCenter }
            }
        }
        Row {
            id: trail
            spacing: 6
            x: ir.buttonsBelow ? 54 : parent.width - width - 8
            y: ir.buttonsBelow ? parent.height - height - 9 : (parent.height - height) / 2
        }
    }

    // повзунок гучності: іконка (клік — вимкнути звук), доріжка, відсоток
    component VolSlider: Item {
        id: vs
        property real value: 0              // 0..max
        property real max: 100
        property bool muted: false
        property string icon: "󰕾"
        property string label: ""
        signal moved(real v)
        signal iconClicked()
        property real shown: value
        property real grow: 0                    // при відкритті заповнення набігає від нуля
        SequentialAnimation on grow { running: root.cardOn; PauseAnimation { duration: 160 } NumberAnimation { from: 0; to: 1; duration: 900; easing.type: Easing.OutQuint } }
        property bool drag: false
        onValueChanged: if (!drag) shown = value
        width: parent ? parent.width : 300
        height: label.length ? 50 : 36

        Label { visible: vs.label.length > 0; x: 44; width: parent.width - 100; text: vs.label; font.pixelSize: S.px(11); color: root.cSub }
        Rectangle {
            id: ib
            y: vs.label.length ? 14 : 0
            width: 34; height: 34; radius: 11
            color: ibm.containsMouse ? root.cCardHover : root.cCard
            Behavior on color { ColorAnimation { duration: 160 } }
            Glass { rim: 0.4; lens: 5 }
            Icon { id: vsi; anchors.centerIn: parent; text: vs.muted ? (vs.icon === "󰍬" ? "󰍭" : "󰝟") : vs.icon; font.pixelSize: 16; color: vs.muted ? root.cWarn : root.cText
                   Behavior on color { ColorAnimation { duration: 200 } }
                   onTextChanged: vsA.restart()
                   scale: 1 + 0.16 * Math.min(1, vs.shown / vs.max) * (tma.pressed ? 1 : 0)            // тягнеш гучніше — іконка більшає
                   Behavior on scale { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.004 } }
                   SequentialAnimation { id: vsA                                                       // вимкнули / увімкнули — хитнулась
                       NumberAnimation { target: vsi; property: "rotation"; to: -16; duration: 70 }
                       NumberAnimation { target: vsi; property: "rotation"; to: 12; duration: 110 }
                       NumberAnimation { target: vsi; property: "rotation"; to: 0; duration: 260; easing.type: Easing.OutBack } } }
            MouseArea { id: ibm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: vs.iconClicked() }
        }
        Item {
            id: track
            x: 44; y: ib.y
            width: parent.width - 44 - 50
            height: 34
            Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 16; height: 10; radius: 5; color: S.a(S.text, 0.10); Glass { rim: 0.42; lens: 3 } }
            Rectangle {
                x: 8; anchors.verticalCenter: parent.verticalCenter; height: 10; radius: 5; width: vk.x + vk.width / 2 - x
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: vs.muted ? root.cSub : root.cAccent }
                    GradientStop { position: 1; color: vs.muted ? root.cSub : S.grad }
                }
                Glass { rim: 0.8; lens: 3 }
            }
            Rectangle {
                id: vk
                width: 20; height: 20; radius: 10
                anchors.verticalCenter: parent.verticalCenter
                x: (track.width - width) * Math.max(0, Math.min(1, vs.shown / vs.max)) * vs.grow
                Behavior on x { enabled: !vs.drag && vs.grow === 1; NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                color: Qt.rgba(1, 1, 1, 0.92); Glass { rim: 1; lens: 5; glow: S.a(vs.muted ? S.sub : S.accent, 0.8) }
                scale: tma.pressed ? 1.3 : tma.containsMouse ? 1.15 : 1
                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
            }
            Rectangle {                          // хвилька світла від ручки, коли її взяли
                anchors.centerIn: vk; width: 20; height: 20; radius: 10; color: "transparent"; border.width: 2; border.color: vs.muted ? S.sub : S.accent
                scale: tma.pressed ? 2 : 1; opacity: tma.pressed ? 0.5 : 0; visible: opacity > 0
                Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: 260 } }
            }
            MouseArea {
                id: tma
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                function upd(mx) { vs.shown = Math.round(Math.max(0, Math.min(1, (mx - 10) / (track.width - 20))) * vs.max); vs.moved(vs.shown) }
                onPressed: (m) => { vs.drag = true; upd(m.x) }
                onPositionChanged: (m) => { if (pressed) upd(m.x) }
                onReleased: vs.drag = false
                onWheel: (w) => { vs.shown = Math.max(0, Math.min(vs.max, vs.shown + (w.angleDelta.y > 0 ? 5 : -5))); vs.moved(vs.shown) }
            }
        }
        Label { x: parent.width - 44; y: ib.y; width: 44; height: 34; horizontalAlignment: Text.AlignRight; text: Math.round(vs.shown) + "%"; font.weight: Font.DemiBold; font.pixelSize: S.px(12) }
    }

    // вибір зі списку: кнопка з поточним варіантом і ▾, клік — список з галочкою, вибір — згорнути
    component DevPicker: Column {
        id: pk
        property var options: []           // [{ label, sub, icon, selected, args: [...] }]
        property bool expanded: false
        readonly property var cur: options.find(o => o.selected) || options[0] || null
        width: parent ? parent.width : 300
        spacing: 4
        Rectangle {
            width: parent.width; height: 46; radius: 16
            color: hm.containsMouse || pk.expanded ? root.cCardHover : root.cCard
            Behavior on color { ColorAnimation { duration: 180 } }
            Glass { rim: pk.expanded ? 0.6 : 0.36; lens: 6 }
            Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; text: pk.cur ? pk.cur.icon : ""; font.pixelSize: 16; color: root.cAccent }
            Column {
                x: 40; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 40 - 36
                Label { width: parent.width; text: pk.cur ? pk.cur.label : "—"; font.weight: Font.DemiBold; font.pixelSize: S.px(12) }
                Label { width: parent.width; visible: !!(pk.cur && pk.cur.sub); text: pk.cur ? (pk.cur.sub || "") : ""; font.pixelSize: S.px(10); color: root.cSub }
            }
            Icon {
                anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                text: "󰅀"; font.pixelSize: S.px(16); color: root.cSub
                rotation: pk.expanded ? 180 : 0
                Behavior on rotation { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
            }
            MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pk.expanded = !pk.expanded }
        }
        Item {
            width: parent.width
            height: pk.expanded ? optCol.implicitHeight : 0
            clip: true
            opacity: pk.expanded ? 1 : 0
            Behavior on height { NumberAnimation { duration: S.mid; easing.type: Easing.OutQuint } }
            Behavior on opacity { NumberAnimation { duration: 150 } }
            Column {
                id: optCol
                width: parent.width
                spacing: 2
                Repeater {
                    model: pk.options.length
                    Rectangle {
                        required property int index; readonly property var modelData: root.at(pk.options, index)
                        id: opr
                        width: optCol.width; height: 38; radius: 10
                        property real k: pk.expanded ? 1 : 0              // пункти списку в'їжджають один за одним
                        Behavior on k { SequentialAnimation { PauseAnimation { duration: pk.expanded ? 40 + opr.index * 35 : 0 } NumberAnimation { duration: 300; easing.type: Easing.OutQuint } } }
                        opacity: k; transform: Translate { x: (1 - opr.k) * -14 }
                        color: om.containsMouse ? root.cCardHover : "transparent"
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; text: modelData.selected ? "󰄬" : ""; font.pixelSize: 15; color: root.cAccent; width: 18 }
                        Icon { x: 36; anchors.verticalCenter: parent.verticalCenter; text: modelData.icon; font.pixelSize: 14; color: root.cSub }
                        Column {
                            x: 60; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 70
                            Label { width: parent.width; text: modelData.label; font.pixelSize: S.px(12); font.weight: Font.DemiBold; opacity: modelData.off ? 0.5 : 1 }
                            Label { width: parent.width; visible: !!modelData.sub; text: modelData.sub || ""; font.pixelSize: S.px(10); color: root.cSub }
                        }
                        MouseArea {
                            id: om; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { for (const a of modelData.args) root.fire(a); pk.expanded = false }
                        }
                    }
                }
            }
        }
    }

    component Bar: Item {
        id: bar
        property real value: 0
        property string label: ""
        property string rtext: ""
        property string icon: ""
        property real grow: 0
        SequentialAnimation on grow { running: root.cardOn; PauseAnimation { duration: 180 } NumberAnimation { from: 0; to: 1; duration: 1000; easing.type: Easing.OutQuint } }
        width: parent ? parent.width : 100
        height: 38
        Row {
            spacing: 6
            width: bar.width - rlab.implicitWidth - 10
            clip: true
            Icon { text: bar.icon; font.pixelSize: 13; color: root.cSub; width: 16 }
            Label { text: bar.label; font.pixelSize: S.px(12); color: root.cSub; width: parent.width - 22; elide: Text.ElideRight }
        }
        Label { id: rlab; anchors.right: parent.right; text: bar.rtext; font.pixelSize: S.px(12); font.weight: Font.DemiBold }
        Rectangle {
            y: 23; width: parent.width; height: 8; radius: 4
            Glass { rim: 0.35; lens: 3; z: 1; visible: !S.nothing }
            color: S.nothing ? "transparent" : Qt.rgba(1, 1, 1, 0.10)
            Row {                                          // Nothing: смуга — ряд діодів, понад 85 % червоніють
                visible: S.nothing; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                Repeater { id: leds; model: S.nothing ? Math.floor((bar.width + 3) / 8) : 0
                    Rectangle { required property int index; readonly property real v: Math.max(0, Math.min(1, bar.value * bar.grow * leds.count - index))
                                width: 5; height: 5; radius: 2.5; color: index / leds.count > 0.85 ? S.red : S.text; opacity: 0.14 + 0.86 * v; Behavior on opacity { NumberAnimation { duration: 160 } } } }
            }
            Rectangle {
                visible: !S.nothing
                width: Math.max(8, parent.width * Math.min(1, Math.max(0, bar.value)) * bar.grow)
                height: parent.height; radius: 4
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: bar.value > 0.85 ? root.cWarn : root.cAccent }
                    GradientStop { position: 1; color: bar.value > 0.85 ? root.cWarn : S.grad }
                }
                Behavior on width { enabled: bar.grow === 1; NumberAnimation { duration: 700; easing.type: Easing.OutQuint } }
            }
        }
    }

    // заголовок вікна: іконка, назва, праворуч — що завгодно
    component Header: Item {
        id: hd
        property string icon: ""
        property string title: ""
        default property alias rightItems: rr.data
        width: parent ? parent.width : 300
        height: 30
        Row {
            spacing: 10; anchors.verticalCenter: parent.verticalCenter
            Rectangle {
                width: 30; height: 30; radius: 10
                gradient: Gradient { GradientStop { position: 0; color: root.cAccent } GradientStop { position: 1; color: S.grad } }
                Icon { anchors.centerIn: parent; text: hd.icon; font.pixelSize: 16; color: root.cOnAccent }
                SequentialAnimation on scale { running: root.cardOn; NumberAnimation { from: 0.3; to: 0.3; duration: 60 } NumberAnimation { to: 1; duration: 560; easing.type: Easing.OutBack; easing.overshoot: 2.2 } }
                NumberAnimation on rotation { running: root.cardOn; from: -50; to: 0; duration: 700; easing.type: Easing.OutBack }
            }
            Label { anchors.verticalCenter: parent.verticalCenter; text: hd.title; font.family: S.dot; font.variableAxes: S.dotAxes; font.pixelSize: S.nothing && S.dot === "Handjet" ? S.px(23) : S.px(16); font.weight: S.dot === "Handjet" ? Font.Medium : Font.DemiBold }
        }
        Row { id: rr; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 8 }
    }

    // ════════════════════ вікно ════════════════════
    PanelWindow {
        id: win
        visible: root.view !== "" && root.view !== "power" && Sh.guarded
        screen: root.screenNow()
        color: "transparent"
        anchors { top: true; left: root.lastSide; right: !root.lastSide }
        margins { top: S.top; left: 10; right: 10 }
        // вікно сталої висоти (до низу екрана), анімується лише картка всередині — без зміни розміру
        // поверхні Wayland на кожному кадрі (саме це давало ривки при розгортанні списків)
        implicitWidth: 420
        implicitHeight: (screen ? screen.height : 1080) - 60
        mask: Region { width: root.open ? card.width : 0; height: root.open ? card.height : 0 }      // числа, а не item: item рахує місце лише раз — посеред анімації появи
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "glass"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        Rectangle {
            id: card
            width: 420
            height: body.implicitHeight + 32
            radius: S.r
            color: "transparent"
            Backdrop { id: bd; settle: Sh.settle; screen: win.screen; active: win.visible; onReadyChanged: card.up = ready }
            Liquid { backdrop: bd; tint: S.liquid; glow: S.a(S.accent, 0.3); shine: card.on; at: Qt.point(root.lastSide ? 10 : bd.size.width - 10 - win.width, S.top) }
            Cascade { id: cs }
            onOnChanged: { root.cardOn = on; if (on) cs.run(body.cur) }
            Connections { target: root; function onViewChanged() { if (card.on && root.view !== "") Qt.callLater(() => cs.run(body.cur)) } }
            focus: true
            Keys.onEscapePressed: root.mode = ""




            // поява: виїжджає згори з легким пружинням
            property bool up: false
            readonly property bool on: up && root.open
            opacity: on ? 1 : 0
            y: on ? 0 : -18
            scale: on ? 1 : root.open ? 0.84 : 0.93
            transformOrigin: root.lastSide ? Item.TopLeft : Item.TopRight
            Behavior on opacity { NumberAnimation { duration: 180 } }
            Behavior on y { NumberAnimation { duration: S.mid; easing.type: Easing.OutQuint } }
            Behavior on scale { NumberAnimation { duration: root.open ? 480 : 200; easing.type: root.open ? Easing.OutBack : Easing.InQuad; easing.overshoot: 1.05 } }
            Behavior on height { enabled: grown.done; NumberAnimation { duration: S.mid; easing.type: Easing.OutQuint } }
            Timer { id: grown; property bool done: false; interval: 200; readonly property string v: root.view; onVChanged: { done = false; if (v !== "") restart() } onTriggered: done = true }        // поки відкривається — одразу правильна висота
            layer.enabled: true          // картка малюється як текстура — рівні 60+ кадрів при анімаціях
            layer.smooth: true

            Item {                  // обрізання по картці — вміст не стирчить, поки міняється висота
                anchors.fill: parent; anchors.margins: 1; clip: true
                Column {
                    id: body
                    readonly property Item cur: { for (const l of children) if (l.active && l.item) return l.item; return null }
                    x: 15; y: 15
                    width: parent.width - 30
                    spacing: 12

                    Loader { width: parent.width; active: root.view === "audio"; visible: active; sourceComponent: audioView }
                    Loader { width: parent.width; active: root.view === "net"; visible: active; sourceComponent: netView }
                    Loader { width: parent.width; active: root.view === "bt";  visible: active; sourceComponent: btView }
                    Loader { width: parent.width; active: root.view === "sys"; visible: active; sourceComponent: sysView }
                    Loader { width: parent.width; active: root.view === "cal"; visible: active; sourceComponent: calView }
                    Loader { width: parent.width; active: root.view === "dev"; visible: active; sourceComponent: devView }

                    Label {
                        width: parent.width
                        visible: root.status.length > 0
                        text: root.status
                        color: root.cWarn
                        wrapMode: Text.Wrap
                        font.pixelSize: S.px(11)
                    }
                }
            }
        }
    }

    // ════════════════════ ЗВУК ════════════════════
    Component {
        id: audioView
        Column {
            spacing: 12
            readonly property var sinks: root.audio.sinks || []
            readonly property var sources: root.audio.sources || []
            readonly property var apps: root.audio.apps || []
            readonly property var sink: sinks.find(x => x.default) || sinks[0] || null
            readonly property var src: sources.find(x => x.default) || sources[0] || null
            // «Пристрій — порт» для списку; вибір = зробити пристрій основним + перемкнути порт
            function opts(list, kind) {
                const out = []
                for (const d of list) {
                    const ports = d.ports && d.ports.length ? d.ports : [null]
                    for (const p of ports) {
                        const name = p ? p.desc : d.desc
                        const ic = kind === "source" ? (p && /headset/.test(p.name) ? "󰋎" : "󰍬")
                                 : (d.bt || (p && /headphone|headset/.test(p.name)) ? "󰋋" : (p && /speaker/.test(p.name) ? "󰓃" : "󰕾"))
                        const args = [["audio-default", kind, d.name]]
                        if (p) args.push(["audio-port", kind, d.name, p.name])
                        out.push({ label: name + (p && p.off ? " (не підключено)" : ""), sub: p ? d.desc : "",
                                   icon: ic, off: p ? p.off : false,
                                   selected: d.default && (!p || d.port === p.name), args: args })
                    }
                }
                return out
            }
            readonly property var players: root.mediaPlayers()

            Header {
                icon: "󰕾"; title: "Звук"
                Btn { icon: "󰒓"; text: "Налаштування"; hint: "Win+I → Звук: пристрої, мікрофон, автоперемикання"; onClicked: { root.mode = ""; Sh.settings(12, "") } }
                Btn { icon: "󰕾"; text: "Мікшер"; hint: "pavucontrol — звук кожної програми окремо"; onClicked: root.sh("pavucontrol") }
            }

            // хвилька
            Rectangle {
                id: waveBox
                property real sweep: 0
                SequentialAnimation on sweep { running: root.cardOn; PauseAnimation { duration: 200 } NumberAnimation { from: 0; to: 1; duration: 850; easing.type: Easing.OutSine } }
                width: parent.width; height: 56; radius: 14
                color: root.cCard
                Glass { rim: 0.36; lens: 6 }
                Row {
                    anchors.centerIn: parent
                    spacing: 3
                    Repeater {
                        model: 36
                        Rectangle {
                            required property int index
                            readonly property real v: root.cavaVals.length > index ? root.cavaVals[index] / 100 : 0
                            width: 7; radius: 3.5
                            readonly property real d: waveBox.sweep * 26 - Math.abs(index - 17.5)          // при відкритті хвиля пробігає від середини до країв
                            height: Math.max(4, v * 44, d > 0 && d < 8 ? 4 + 30 * Math.sin(d / 8 * Math.PI) : 0)
                            anchors.verticalCenter: parent.verticalCenter
                            color: S.a(Qt.tint(S.accent, S.a(S.accent2, Math.min(0.8, v))), 0.55 + v * 0.45)
                            Behavior on height { enabled: waveBox.sweep === 0 || waveBox.sweep === 1; NumberAnimation { duration: 60 } }
                        }
                    }
                }
            }

            SectionTitle { text: "ВИХІД" }
            VolSlider {
                visible: sink !== null
                value: Math.round(Stat.vol * 100)
                max: 150
                muted: Stat.muted
                icon: sink && sink.bt ? "󰋋" : "󰕾"
                label: sink ? sink.desc : ""
                onMoved: (v) => Stat.setVol(v / 100, 1.5)
                onIconClicked: Stat.mute()
            }
            DevPicker { options: opts(sinks, "sink") }

            SectionTitle { text: "МІКРОФОН" }
            VolSlider {
                visible: src !== null
                value: Math.round(Stat.micVol * 100)
                max: 100
                muted: Stat.micMuted
                icon: "󰍬"
                label: src ? src.desc : ""
                onMoved: (v) => Stat.setMic(v / 100)
                onIconClicked: Stat.muteMic()
            }
            DevPicker { options: opts(sources, "source") }

            SectionTitle { text: "ПРОГРАМИ"; visible: apps.length > 0 }
            Repeater {
                model: apps.length
                VolSlider {
                    required property int index; readonly property var modelData: root.at(apps, index)
                    value: modelData.vol
                    max: 150
                    muted: modelData.muted
                    icon: "󰎆"
                    label: modelData.name + (modelData.media ? " · " + modelData.media : "")
                    onMoved: (v) => appT.go(v)
                    onIconClicked: root.fire(["audio-mute", "app", String(modelData.id)])
                    Timer { id: appT; property real v: 0; interval: 60; function go(x) { v = x; if (!running) start() } onTriggered: Quickshell.execDetached(["pactl", "set-sink-input-volume", String(modelData.id), Math.round(v) + "%"]) }
                }
            }

            SectionTitle { text: "ПЛЕЄРИ"; visible: players.length > 0 }
            Repeater {
                model: players.length
                Rectangle {
                    required property int index; readonly property var modelData: root.at(players, index)
                    readonly property var p: modelData
                    width: parent.width; height: 74; radius: 16
                    color: root.cCard
                    Glass { rim: 0.36; lens: 6 }
                    Rectangle {
                        x: 10; anchors.verticalCenter: parent.verticalCenter
                        width: 54; height: 54; radius: 12
                        color: root.cCardHover
                        RoundImage { id: pArt; anchors.fill: parent; source: root.artOf(p); radius: 12; maxSide: 128 }   // кути справді заокруглені
                        Icon { anchors.centerIn: parent; visible: pArt.status !== Image.Ready; text: "󰝚"; color: root.cSub }
                    }
                    Column {
                        x: 74; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 74 - 120
                        spacing: 2
                        Label { width: parent.width; text: String(p.trackTitle || p.identity || "").replace(/^\(\d+\)\s*/, "").replace(/\s+[-–—]\s+YouTube$/i, ""); font.weight: Font.DemiBold; elide: Text.ElideRight }
                        Label { width: parent.width; text: (p.trackArtist || "") + (p.trackArtist ? " · " : "") + (root.isPlasma(p) ? "Браузер" : (p.identity || "")); font.pixelSize: S.px(11); color: root.cSub; elide: Text.ElideRight }
                    }
                    Row {
                        anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Btn { width: 32; icon: "󰒮"; hint: "Попередній трек"; onClicked: p.previous() }
                        Btn { width: 38; primary: true; icon: p.isPlaying ? "󰏤" : "󰐊"; onClicked: p.togglePlaying() }
                        Btn { width: 32; icon: "󰒭"; hint: "Наступний трек"; onClicked: p.next() }
                    }
                }
            }
        }
    }

    // ════════════════════ МЕРЕЖА ════════════════════
    Component {
        id: netView
        Column {
            spacing: 12
            readonly property var eth: root.net.ethernet || []
            readonly property var nets: root.net.wifi || []
            readonly property var act: eth.find(x => x.connected) || null
            readonly property var profiles: root.net.profiles || []

            Header {
                icon: "󰛳"; title: "Мережа"
                Label {
                    text: root.net.ethernet === undefined ? "" : root.net.active ? "● Підключено" : "● Немає з'єднання"
                    color: root.net.active ? root.cGood : root.cWarn
                    font.pixelSize: S.px(12)
                }
            }

            // ── активне з'єднання: деталі й швидкість ──
            Rectangle {
                width: parent.width
                visible: act !== null
                height: detCol.implicitHeight + 24; radius: 16
                color: root.cCard; Glass { rim: 0.34; lens: 6 }
                Column {
                    id: detCol
                    x: 14; y: 12; width: parent.width - 28
                    spacing: 8
                    Row {
                        spacing: 10
                        Icon { text: "󰈀"; font.pixelSize: 22; color: root.cAccent }
                        Column {
                            Label { text: act ? act.name : ""; font.weight: Font.DemiBold }
                            Label { text: act ? ("Дротове · " + (act.speed > 0 ? act.speed + " Мбіт/с · " : "") + act.dev) : ""; font.pixelSize: S.px(11); color: root.cSub }
                        }
                    }
                    Row {
                        spacing: 18
                        Row { spacing: 6; Icon { text: "󰇚"; font.pixelSize: 14; color: root.cGood; Flow1 { on: root.rxRate > 20000; dist: 3 } } Label { width: 92; text: root.fmtRate(root.rxRate); font.weight: Font.DemiBold } }
                        Row { spacing: 6; Icon { text: "󰕒"; font.pixelSize: 14; color: root.cAccent; Flow1 { on: root.txRate > 20000; dist: -3 } } Label { width: 92; text: root.fmtRate(root.txRate); font.weight: Font.DemiBold } }
                    }
                    Grid {
                        columns: 2; columnSpacing: 16; rowSpacing: 3
                        Label { text: "IP"; color: root.cSub; font.pixelSize: S.px(12) }
                        Label { text: act ? act.ip : ""; font.pixelSize: S.px(12) }
                        Label { text: "Шлюз"; color: root.cSub; font.pixelSize: S.px(12) }
                        Label { text: act ? act.gateway : ""; font.pixelSize: S.px(12) }
                        Label { text: "DNS"; color: root.cSub; font.pixelSize: S.px(12) }
                        Label { text: act ? (act.dns || []).join(", ") : ""; font.pixelSize: S.px(12) }
                        Label { text: "MAC"; color: root.cSub; font.pixelSize: S.px(12) }
                        Label { text: act ? act.mac : ""; font.pixelSize: S.px(12) }
                    }
                    Row {
                        spacing: 8
                        Btn { text: root.busy === "eth" ? "…" : "Відключити"; danger: true; icon: "󰅖"; onClicked: root.act("eth", ["net-down", act.name]) }
                        Btn { text: "Скопіювати IP"; icon: "󰆏"; onClicked: Quickshell.execDetached(["sh", "-c", "printf %s '" + act.ip + "' | wl-copy"]) }
                    }
                }
            }
            ItemRow {
                visible: act === null && eth.length > 0
                width: parent.width
                icon: "󰈂"
                title: eth.length ? (eth[0].name || eth[0].dev) : ""
                sub: "Кабель не підключено або з'єднання вимкнено"
                trailing: Btn { text: "Підключити"; primary: true; visible: eth.length > 0 && eth[0].name; onClicked: root.act("eth", ["net-up", eth[0].name]) }
            }

            // ── Wi-Fi ── (адаптера нема зовсім — розділу теж; є, але не працює — пояснюємо чому)
            Item {
                id: wfHead
                readonly property bool none: root.net.wifiHw !== true && !Hw.wifi && /не знайдено/.test(root.net.wifiNote || "не знайдено")
                visible: !none
                width: parent.width; height: 26
                SectionTitle { text: "WI-FI"; anchors.verticalCenter: parent.verticalCenter }
                Switch {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    allowed: root.net.wifiHw === true
                    on: root.net.wifiOn === true
                    onToggled: root.act("wifi", ["wifi", on ? "off" : "on"])
                }
            }
            Rectangle {
                width: parent.width
                visible: root.net.wifiHw !== true && !wfHead.none
                height: noWifi.implicitHeight + 20; radius: 12
                color: root.cCard
                Glass { rim: 0.36; lens: 6 }
                Label {
                    id: noWifi
                    x: 12; y: 10; width: parent.width - 24
                    wrapMode: Text.Wrap; elide: Text.ElideNone
                    color: root.cSub; font.pixelSize: S.px(12)
                    text: root.net.wifiNote || "Wi-Fi-адаптер не знайдено"
                }
            }
            Item {        // список + смуга прокрутки разом (у Column прив'язки anchors не працюють)
                width: parent.width
                height: Math.min(nets.length * 54, 54 * 5)
                visible: nets.length > 0
                Flickable {
                    id: popFlick1
                    width: parent.width - 14       // місце для смуги прокрутки
                    visible: nets.length > 0
                    height: parent.height
                    contentHeight: netCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: netCol
                        width: parent.width
                        spacing: 2
                        Repeater {
                            model: nets.length
                            Column {
                                required property int index; readonly property var modelData: root.at(nets, index)
                                width: netCol.width
                                spacing: 4
                                ItemRow {
                                    width: parent.width
                                    icon: modelData.signal > 75 ? "󰤨" : modelData.signal > 50 ? "󰤥" : modelData.signal > 25 ? "󰤢" : "󰤟"
                                    highlight: modelData.active
                                    title: modelData.ssid
                                    sub: (modelData.active ? "Підключено · " : (modelData.known ? "Збережена · " : "")) + "сигнал " + modelData.signal + "%" + (modelData.secure ? " · 󰌾" : " · відкрита")
                                    onClicked: {
                                        if (modelData.active) root.act("w:" + modelData.ssid, ["net-down", modelData.ssid])
                                        else if (modelData.secure && !modelData.known) root.pwFor = modelData.ssid
                                        else root.act("w:" + modelData.ssid, ["wifi-connect", modelData.ssid])
                                    }
                                    trailing: Btn { text: root.busy === "w:" + modelData.ssid ? "…" : (modelData.active ? "Відключити" : "Підключити"); primary: !modelData.active }
                                }
                                Row {
                                    visible: root.pwFor === modelData.ssid
                                    spacing: 6
                                    x: 54
                                    Rectangle {
                                        width: netCol.width - 54 - okBtn.width - 6; height: 34; radius: 17
                                        color: root.cCard; Glass { rim: 0.4; lens: 5 }
                                        TextInput { font.family: S.sans;
                                            id: pw
                                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                            verticalAlignment: TextInput.AlignVCenter
                                            color: root.cText; font.pixelSize: S.px(13)
                                            echoMode: TextInput.Password
                                            focus: root.pwFor === modelData.ssid
                                            onAccepted: okBtn.clicked()
                                            Text { font.family: S.sans; anchors.verticalCenter: parent.verticalCenter; visible: !pw.text.length; text: "Пароль"; color: root.cSub; font.pixelSize: S.px(13) }
                                        }
                                    }
                                    Btn {
                                        id: okBtn
                                        primary: true; text: "OK"
                                        onClicked: { root.act("w:" + modelData.ssid, ["wifi-connect", modelData.ssid, pw.text]); root.pwFor = "" }
                                    }
                                }
                            }
                        }
                    }
                }
                ScrollPad { flick: popFlick1; color: root.cText; accent: root.cAccent }
            }

            // ── збережені з'єднання ──
            SectionTitle { text: "ЗБЕРЕЖЕНІ З'ЄДНАННЯ"; visible: profiles.length > 0 }
            Repeater {
                model: profiles.length
                ItemRow {
                    required property int index; readonly property var modelData: root.at(profiles, index)
                    width: parent.width; height: 44
                    icon: modelData.type === "wifi" ? "󰖩" : modelData.type === "vpn" ? "󰖂" : "󰈀"
                    title: modelData.name
                    sub: modelData.active ? "Активне · " + modelData.dev : "Не активне"
                    trailing: Btn {
                        text: root.busy === "p:" + modelData.name ? "…" : (modelData.active ? "Вимкнути" : "Увімкнути")
                        onClicked: root.act("p:" + modelData.name, ["net-profile", modelData.active ? "down" : "up", modelData.name])
                    }
                }
            }

            Row {
                spacing: 8
                Btn { icon: "󰐕"; text: "Додати з'єднання"; onClicked: root.sh("nm-connection-editor --create") }
                Btn { icon: "󰒓"; text: "Налаштування"; hint: "Win+I → Мережа"; onClicked: { root.mode = ""; Sh.settings(13, "") } }
            }
        }
    }

    // ════════════════════ BLUETOOTH ════════════════════
    Component {
        id: btView
        Column {
            spacing: 12
            readonly property var devs: root.bt.devices || []
            readonly property var paired: devs.filter(d => d.paired)
            readonly property var found: devs.filter(d => !d.paired)
            readonly property bool scanning: root.busy === "scan" || root.bt.discovering === true

            function devIcon(i) {
                if (/headset|headphone|audio/.test(i)) return "󰋋"
                if (/mouse/.test(i)) return "󰍽"
                if (/keyboard/.test(i)) return "󰌌"
                if (/phone/.test(i)) return "󰏲"
                if (/computer/.test(i)) return "󰟀"
                if (/gaming|joystick/.test(i)) return "󰊴"
                return "󰂯"
            }
            function devType(i) {
                if (/headset|headphone/.test(i)) return "Навушники"
                if (/audio/.test(i)) return "Аудіо"
                if (/mouse/.test(i)) return "Миша"
                if (/keyboard/.test(i)) return "Клавіатура"
                if (/phone/.test(i)) return "Телефон"
                if (/computer/.test(i)) return "Комп'ютер"
                if (/gaming|joystick/.test(i)) return "Геймпад"
                return "Пристрій"
            }
            function sig(r) { return r === undefined ? "" : (r > -60 ? " · сигнал сильний" : r > -75 ? " · сигнал середній" : " · сигнал слабкий") }

            Header {
                icon: root.bt.powered ? "󰂯" : "󰂲"; title: "Bluetooth"
                Switch {
                    allowed: root.bt.available === true && root.busy !== "power"
                    on: root.bt.powered === true
                    onToggled: root.act("power", ["bt-power", on ? "off" : "on"])
                }
            }

            Label { visible: root.bt.available === false; text: "Bluetooth-адаптер не знайдено"; color: root.cSub }
            Label { visible: root.bt.available === true && !root.bt.powered; text: "Bluetooth вимкнено — увімкни перемикачем угорі"; color: root.cSub }

            Rectangle {
                visible: root.bt.powered === true
                width: parent.width; height: 50; radius: 14
                color: root.cCard
                Glass { rim: 0.36; lens: 6 }
                Column {
                    x: 14; anchors.verticalCenter: parent.verticalCenter
                    Label { text: "Видимий для інших"; font.weight: Font.DemiBold }
                    Label { text: "ім'я: " + (root.bt.alias || ""); font.pixelSize: S.px(11); color: root.cSub }
                }
                Switch {
                    anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                    on: root.bt.discoverable === true
                    onToggled: root.act("disc", ["bt-discoverable", on ? "off" : "on"])
                }
            }

            SectionTitle { text: "МОЇ ПРИСТРОЇ"; visible: paired.length > 0 }
            Repeater {
                model: paired.length
                ItemRow {
                    required property int index; readonly property var modelData: root.at(paired, index)
                    width: parent.width
                    icon: devIcon(modelData.icon)
                    highlight: modelData.connected
                    title: modelData.name
                    sub: devType(modelData.icon) + " · " + (modelData.connected ? "підключено" : "не підключено")
                    battery: modelData.battery >= 0 ? modelData.battery : -1
                    sub2: [sig(modelData.rssi).replace(/^ · /, ""),
                           modelData.auto ? "󰑓 підключається сам" : ""].filter(x => x.length).join("  ·  ")
                    buttonsBelow: true
                    trailing: [
                        Btn {
                            text: root.busy === modelData.mac ? "…" : (modelData.connected ? "Відключити" : "Підключити")
                            primary: !modelData.connected
                            hint: modelData.connected ? "Відключити зараз (пристрій лишається у списку)" : "Підключити зараз"
                            onClicked: root.act(modelData.mac, [modelData.connected ? "bt-disconnect" : "bt-connect", modelData.mac])
                        },
                        Btn { icon: "󰑓"; text: "Авто"; active: modelData.auto === true
                              hint: modelData.auto ? "Автопідключення увімкнено: пристрій підключається сам, щойно його ввімкнеш. Клік — вимкнути"
                                                   : "Автопідключення: підключатися самим, щойно пристрій увімкнено й поруч"
                              onClicked: root.act(modelData.mac, ["bt-auto", modelData.mac, modelData.auto ? "off" : "on"]) },
                        Btn { icon: "󰆴"; danger: true; width: 30; hint: "Забути пристрій (щоб знову підключити — спарити заново)"
                              onClicked: root.act(modelData.mac, ["bt-remove", modelData.mac]) }
                    ]
                }
            }

            Btn {
                visible: root.bt.powered === true
                width: parent.width
                height: 36
                primary: !scanning
                active: scanning
                spin: scanning
                icon: scanning ? "󰑐" : "󰐕"
                text: scanning ? "Шукаю пристрої поруч…" : "Додати пристрій"
                onClicked: if (!scanning) root.act("scan", ["bt-scan"])
            }
            Label {
                visible: scanning && found.length === 0
                width: parent.width; wrapMode: Text.Wrap; elide: Text.ElideNone
                text: "Переведи пристрій у режим створення пари (зазвичай — затиснути кнопку живлення / Bluetooth)."
                color: root.cSub; font.pixelSize: S.px(11)
            }

            SectionTitle { text: "ЗНАЙДЕНІ ПОРУЧ"; visible: found.length > 0 }
            Item {        // список + смуга прокрутки разом (у Column прив'язки anchors не працюють)
                width: parent.width
                height: Math.min(found.length * 54, 54 * 4)
                visible: found.length > 0
                Flickable {
                    id: popFlick2
                    width: parent.width - 14       // місце для смуги прокрутки
                    visible: found.length > 0
                    height: parent.height
                    contentHeight: foundCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: foundCol
                        width: parent.width
                        spacing: 2
                        Repeater {
                            model: found.length
                            ItemRow {
                                required property int index; readonly property var modelData: root.at(found, index)
                                width: foundCol.width
                                icon: devIcon(modelData.icon)
                                title: modelData.name
                                sub: devType(modelData.icon) + " · новий" + sig(modelData.rssi)
                                onClicked: root.act(modelData.mac, ["bt-connect", modelData.mac])
                                trailing: Btn { text: root.busy === modelData.mac ? "Пару створюю…" : "З'єднати"; primary: true; onClicked: root.act(modelData.mac, ["bt-connect", modelData.mac]) }
                            }
                        }
                    }
                }
                ScrollPad { flick: popFlick2; color: root.cText; accent: root.cAccent }
            }

            Row {
                spacing: 8
                visible: root.bt.available === true
                Btn { icon: "󰒓"; text: "Налаштування Bluetooth"; hint: "Win+I → Bluetooth"; onClicked: { root.mode = ""; Sh.settings(14, "") } }
                Btn { icon: "󰂳"; text: "Файл на пристрій"; onClicked: root.sh("blueman-sendto") }
            }
        }
    }

    // ════════════════════ ДИСКИ Й ПРИСТРОЇ (флешки) ════════════════════
    Component {
        id: devView
        Column {
            spacing: 12
            readonly property var drives: (root.dev.drives || [])

            Header {
                icon: "󱊞"; title: "Диски й пристрої"
                Row {
                    spacing: 6
                    Btn { icon: "󰉋"; text: "Файли"; onClicked: root.sh("dolphin") }
                }
            }

            Label {
                visible: drives.length === 0
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                topPadding: 14; bottomPadding: 14
                text: "Знімних дисків немає\nпідключи флешку — вона змонтується сама"
                color: root.cSub; font.pixelSize: S.px(13)
            }

            Repeater {
                model: drives.length
                Rectangle {
                    id: dcard
                    required property int index; readonly property var modelData: root.at(drives, index)
                    readonly property var d: modelData
                    readonly property var ej: d.eject || ({})
                    readonly property bool ejecting: ej.stage === "sync" || ej.stage === "unmount" || ej.stage === "format"
                    property bool fmtOpen: false
                    property string fmtFs: "exfat"
                    property bool fmtConfirm: false
                    width: parent.width
                    height: dcol.implicitHeight + 24
                    radius: 16
                    color: root.cCard
                    Glass { rim: 0.36; lens: 6 }

                    Column {
                        id: dcol
                        x: 12; y: 12
                        width: parent.width - 24
                        spacing: 10

                        // заголовок диска
                        Item {
                            width: parent.width; height: 38
                            Rectangle {
                                width: 38; height: 38; radius: 12
                                color: S.a(S.accent, 0.16)
                                Icon { anchors.centerIn: parent; text: d.busy ? "󱊟" : "󱊞"; color: root.cAccent; font.pixelSize: 19 }
                            }
                            Column {
                                x: 48; anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 48 - ejectBtn.width - 8
                                Label { width: parent.width; text: d.label; font.weight: Font.DemiBold; elide: Text.ElideRight }
                                Label {
                                    width: parent.width; font.pixelSize: S.px(11); color: root.cSub; elide: Text.ElideRight
                                    text: root.human(d.size) + (d.tran ? " · " + d.tran.toUpperCase() : "")
                                          + (d.read > 1024 || d.write > 1024 ? "  ·  ↓ " + root.fmtRate(d.read) + "  ↑ " + root.fmtRate(d.write) : "")
                                }
                            }
                            Btn {
                                id: ejectBtn
                                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                icon: "󰕓"
                                text: dcard.ej.stage === "format" ? "Форматую…" : dcard.ejecting ? "Від'єдную…" : (dcard.ej.stage === "done" ? "Можна витягати" : "Від'єднати")
                                primary: dcard.ej.stage !== "done"
                                onClicked: if (!dcard.ejecting) root.devRun(["eject", d.path], false)
                            }
                        }

                        Row {
                            spacing: 6
                            Btn { icon: "󰋊"; text: "Форматувати"; active: dcard.fmtOpen; onClicked: { dcard.fmtOpen = !dcard.fmtOpen; dcard.fmtConfirm = false } }
                            Btn { icon: "󰉋"; text: "Відкрити"; visible: d.parts.length > 0; onClicked: root.devRun(["open", d.parts[0].path], true) }
                        }
                        Label {
                            visible: d.parts.length === 0 && !dcard.fmtOpen && !dcard.ejecting
                            width: parent.width; wrapMode: Text.Wrap; font.pixelSize: S.px(12); color: root.cWarn
                            text: "На диску немає розділу з файлами — натисни «Форматувати», щоб ним користуватися"
                        }

                        // ── форматування ──
                        Column {
                            visible: dcard.fmtOpen && !dcard.ejecting
                            width: parent.width
                            spacing: 8
                            Flow {
                                width: parent.width; spacing: 6
                                Repeater {
                                    model: [ { v: "exfat", t: "exFAT", h: "рекомендовано: великі файли, Windows, Mac, ТВ, телефони" },
                                             { v: "vfat",  t: "FAT32", h: "старі пристрої, магнітоли; файли до 4 ГБ" },
                                             { v: "ntfs",  t: "NTFS",  h: "для Windows" },
                                             { v: "ext4",  t: "ext4",  h: "лише для Linux" } ]
                                    Rectangle {
                                        required property var modelData
                                        readonly property bool on: dcard.fmtFs === modelData.v
                                        width: ft.implicitWidth + 24; height: 32; radius: 16
                                        color: on ? root.cAccent : (fm.containsMouse ? root.cCardHover : root.cCard)
                                        Glass { rim: parent.on ? 0.7 : 0.36; lens: 5 }
                                        Behavior on color { ColorAnimation { duration: 130 } }
                                        Label { id: ft; anchors.centerIn: parent; text: modelData.t; font.pixelSize: S.px(12); font.weight: Font.DemiBold; color: parent.on ? root.cOnAccent : root.cText }
                                        MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: { dcard.fmtFs = modelData.v; dcard.fmtConfirm = false } }
                                    }
                                }
                            }
                            Label {
                                width: parent.width; wrapMode: Text.Wrap; font.pixelSize: S.px(11); color: root.cSub
                                text: ({ exfat: "рекомендовано: великі файли, Windows, Mac, ТВ, телефони", vfat: "старі пристрої, магнітоли; файли до 4 ГБ",
                                         ntfs: "для Windows", ext4: "лише для Linux" })[dcard.fmtFs]
                            }
                            Rectangle {
                                width: parent.width; height: 36; radius: 18
                                color: root.cCard
                                Glass { rim: lbl.activeFocus ? 0.75 : 0.38; lens: 5 }
                                TextInput { font.family: S.sans;
                                    id: lbl
                                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: root.cText; font.pixelSize: S.px(13)
                                    maximumLength: dcard.fmtFs === "vfat" ? 11 : 32
                                    clip: true
                                    Label { anchors.verticalCenter: parent.verticalCenter; visible: !lbl.text.length; text: "Назва флешки (необов'язково)"; color: root.cSub; font.pixelSize: S.px(12) }
                                }
                            }
                            Item {
                                width: parent.width; height: 32
                                Label {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - fbtn.width - 10; wrapMode: Text.Wrap
                                    text: "Усі файли на «" + d.label + "» буде знищено"
                                    color: root.cWarn; font.pixelSize: S.px(11)
                                }
                                Btn {
                                    id: fbtn
                                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                    icon: "󰋊"
                                    text: dcard.fmtConfirm ? "Точно? Ще раз" : "Форматувати"
                                    danger: true
                                    primary: dcard.fmtConfirm
                                    onClicked: {
                                        if (!dcard.fmtConfirm) { dcard.fmtConfirm = true; return }
                                        dcard.fmtConfirm = false; dcard.fmtOpen = false
                                        root.devRun(["format", d.path, dcard.fmtFs, lbl.text], false)
                                    }
                                }
                            }
                        }

                        // запис / від'єднання: прогрес
                        Column {
                            visible: d.busy || dcard.ejecting || dcard.ej.stage === "error"
                            width: parent.width
                            spacing: 5
                            Label {
                                width: parent.width; font.pixelSize: S.px(12)
                                color: dcard.ej.stage === "error" ? root.cWarn : root.cText
                                text: dcard.ej.stage === "error" ? (dcard.ej.msg || "Не вдалося від'єднати")
                                    : dcard.ej.stage === "sync" ? "Дописую дані перед від'єднанням… " + (dcard.ej.pct || 0) + "%  (ще " + root.human(dcard.ej.left) + ")"
                                    : dcard.ej.stage === "unmount" ? "Відмонтовую…"
                                    : dcard.ej.stage === "format" ? "Форматую… " + (dcard.ej.msg || "")
                                    : "Йде запис… незаписаних даних: " + root.human(d.pending)
                                wrapMode: Text.Wrap
                            }
                            Rectangle {
                                visible: dcard.ej.stage !== "error"
                                width: parent.width; height: 6; radius: 3
                                color: Qt.rgba(1, 1, 1, 0.08)
                                clip: true
                                Rectangle {
                                    // відомий відсоток — смужка; просто запис — «біжуча» смужка
                                    readonly property bool known: dcard.ejecting
                                    height: parent.height; radius: 3
                                    width: known ? parent.width * Math.max(0.04, (dcard.ej.pct || 0) / 100) : parent.width * 0.3
                                    color: root.cAccent
                                    Behavior on width { NumberAnimation { duration: 300 } }
                                    SequentialAnimation on x {
                                        running: !parent.known && parent.visible
                                        loops: Animation.Infinite
                                        NumberAnimation { from: -60; to: 360; duration: 1300; easing.type: Easing.InOutSine }
                                    }
                                }
                            }
                        }

                        // розділи
                        Repeater {
                            model: d.parts.length
                            Item {
                                required property int index; readonly property var modelData: root.at(d.parts, index)
                                readonly property var p: modelData
                                width: dcol.width; height: 46
                                Column {
                                    width: parent.width - pbtns.width - 10
                                    spacing: 4
                                    Label {
                                        width: parent.width; elide: Text.ElideRight; font.pixelSize: S.px(12)
                                        text: p.label + "  ·  " + (p.fs || "") + (p.mount ? "" : "  ·  не змонтовано")
                                    }
                                    Rectangle {
                                        width: parent.width; height: 5; radius: 2.5
                                        color: Qt.rgba(1, 1, 1, 0.08)
                                        visible: p.mount.length > 0 && p.size > 0
                                        Rectangle {
                                            height: parent.height; radius: 2.5
                                            width: parent.width * Math.min(1, p.used / Math.max(1, p.size))
                                            color: p.used / Math.max(1, p.size) > 0.9 ? root.cWarn : root.cAccent
                                        }
                                    }
                                    Label {
                                        font.pixelSize: S.px(10); color: root.cSub
                                        text: p.mount ? "зайнято " + root.human(p.used) + " з " + root.human(p.size) + " · вільно " + root.human(p.size - p.used) : root.human(p.size)
                                    }
                                }
                                Row {
                                    id: pbtns
                                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6
                                    Btn { icon: "󰉋"; hint: "Відкрити у файлах"; onClicked: root.devRun(["open", p.path], true) }
                                    Btn { icon: "󰋊"; hint: "Що займає місце"; visible: p.mount.length > 0; onClicked: root.sh("filelight '" + p.mount + "'") }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ════════════════════ СИСТЕМА ════════════════════
    Component {
        id: sysView
        Column {
            spacing: 12
            readonly property var bat: root.sys.battery || null
            readonly property var gpu: root.sys.gpu || null

            function statusUk(s) {
                return ({ Charging: "Заряджається", Discharging: "Від батареї", Full: "Заряджено",
                          "Not charging": "Не заряджається" })[s] || s || ""
            }
            function batIcon(p, s) {
                if (s === "Charging") return "󰂄"
                const ic = ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"]
                return ic[Math.max(0, Math.min(10, Math.round(p / 10)))]
            }

            Header {
                icon: "󰍛"; title: "Система"
                Label { text: root.sys.uptime ? "працює " + root.sys.uptime : ""; color: root.cSub; font.pixelSize: S.px(11) }
            }

            Rectangle {
                width: parent.width; height: 76; radius: 16
                color: root.cCard; Glass { rim: 0.34; lens: 6 }
                visible: bat !== null
                Icon { x: 16; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 36; color: root.cAccent; text: bat ? batIcon(bat.pct, bat.status) : ""
                       SequentialAnimation on opacity { running: root.cardOn && Stat.charging; loops: Animation.Infinite; NumberAnimation { to: 0.45; duration: 900; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine } } }
                Column {
                    x: 66; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 66 - 14
                    spacing: 2
                    Row {
                        spacing: 8
                        Label { text: bat ? bat.pct + "%" : ""; font.pixelSize: S.px(21); font.weight: Font.DemiBold }
                        Label { anchors.bottom: parent.bottom; anchors.bottomMargin: 3; text: bat ? statusUk(bat.status) : ""; color: root.cSub; font.pixelSize: S.px(12) }
                    }
                    Label {
                        width: parent.width
                        color: root.cSub; font.pixelSize: S.px(11)
                        text: bat ? [bat.eta ? "залишилось " + bat.eta : "", bat.watts > 0 ? bat.watts + " Вт" : "",
                                     bat.health > 0 ? "стан батареї " + bat.health + "%" : "", bat.ac ? "від мережі 󰚥" : ""].filter(x => x).join(" · ") : ""
                    }
                }
            }

            SectionTitle { text: "РЕЖИМ ЖИВЛЕННЯ" }
            Row {
                width: parent.width
                spacing: 6
                Repeater {
                    model: [
                        { id: "power-saver", name: "Економія", icon: "󰌪" },
                        { id: "balanced", name: "Баланс", icon: "󰾅" },
                        { id: "performance", name: "Потужність", icon: "󰓅" }
                    ]
                    Btn {
                        required property var modelData
                        width: (parent.width - 12) / 3
                        icon: modelData.icon
                        text: modelData.name
                        active: root.sys.profile === modelData.id
                        onClicked: root.pickProfile(modelData.id)
                    }
                }
            }

            SectionTitle { text: "НАВАНТАЖЕННЯ" }
            Grid {
                width: parent.width
                columns: 2
                columnSpacing: 16
                rowSpacing: 6
                Bar { width: (parent.width - 16) / 2; icon: "󰻠"; label: "Процесор"; value: (root.sys.cpu || 0) / 100; rtext: (root.sys.cpu || 0) + "%" }
                Bar { width: (parent.width - 16) / 2; icon: "󰔏"; label: "Температура"; value: (root.sys.temp || 0) / 100; rtext: (root.sys.temp || 0) + "°C" }
                Bar {
                    width: (parent.width - 16) / 2; icon: "󰍛"; label: "Пам'ять"
                    value: root.sys.ram ? root.sys.ram.used / root.sys.ram.total : 0
                    rtext: root.sys.ram ? root.sys.ram.used + " / " + root.sys.ram.total + " ГБ" : ""
                }
                Bar {   // навантаження диска (місце на диску — у розділі «Диски» нижче)
                    width: (parent.width - 16) / 2; icon: "󰋊"; label: "Диск"
                    value: root.sys.io ? root.sys.io.busy / 100 : 0
                    rtext: root.sys.io ? root.sys.io.busy + "%" : ""      // завантаженість; швидкість не пишемо — рядок то довшав, то коротшав
                }
            }

            SectionTitle { text: "ДИСКИ" }
            Column {
                width: parent.width
                spacing: 4
                Repeater {
                    model: ((root.dev.mounts || [])).length
                    Rectangle {
                        required property int index; readonly property var modelData: root.at((root.dev.mounts || []), index)
                        readonly property var m: modelData
                        readonly property real frac: m.used / Math.max(1, m.size)
                        width: parent.width; height: 46; radius: 12
                        color: dma.containsMouse ? root.cCardHover : "transparent"
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Icon { x: 8; anchors.verticalCenter: parent.verticalCenter; text: m.removable ? "󱊞" : (m.mount === "/" ? "󰋊" : "󰉋"); color: root.cSub; font.pixelSize: 16 }
                        Column {
                            x: 34; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 34 - 12
                            spacing: 4
                            Item {
                                width: parent.width; height: 16
                                Label { text: m.mount === "/" ? "Система (/)" : m.mount; font.pixelSize: S.px(12); width: parent.width - 150; elide: Text.ElideMiddle }
                                Label { anchors.right: parent.right; text: root.human(m.used) + " / " + root.human(m.size); font.pixelSize: S.px(12); font.weight: Font.DemiBold }
                            }
                            Rectangle {
                                width: parent.width; height: 5; radius: 2.5
                                color: Qt.rgba(1, 1, 1, 0.08)
                                Rectangle {
                                    height: parent.height; radius: 2.5
                                    width: Math.max(5, parent.width * Math.min(1, frac) * grow); property real grow: 0
                                    SequentialAnimation on grow { running: root.cardOn; PauseAnimation { duration: 260 } NumberAnimation { from: 0; to: 1; duration: 1000; easing.type: Easing.OutQuint } }
                                    color: frac > 0.9 ? root.cWarn : root.cAccent
                                }
                            }
                        }
                        MouseArea {
                            id: dma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: root.sh("filelight '" + m.mount + "'")       // що саме займає місце
                        }
                    }
                }
                Label { text: "клік по диску — що займає місце (Filelight)"; font.pixelSize: S.px(10); color: root.cSub; leftPadding: 8 }
            }

            SectionTitle { text: "ВІДЕОКАРТИ" }
            Column {
                width: parent.width
                spacing: 6
                Repeater {
                    model: (root.sys.gpus || []).length
                    Bar {
                        required property int index; readonly property var modelData: root.at(root.sys.gpus || [], index)
                        width: parent.width
                        icon: modelData.kind === "igpu" ? "󰍹" : "󰢮"
                        label: modelData.name
                        value: modelData.util / 100
                        rtext: modelData.sleeping ? "вимкнена — ввімкнеться для гри" : [modelData.util + "%", modelData.temp ? modelData.temp + "°C" : "",
                               modelData.watts ? modelData.watts + " Вт" : "", modelData.freq ? modelData.freq + " МГц" : ""].filter(x => x).join(" · ")
                    }
                }
                Bar {
                    visible: (root.sys.gpus || []).some(g => g.kind === "dgpu")      // рядок є завжди, навіть коли карта спить, — вікно не міняє висоту
                    width: parent.width; icon: "󰘚"; label: "Відеопам'ять NVIDIA"
                    value: gpu && gpu.memTotal ? gpu.memUsed / gpu.memTotal : 0
                    rtext: gpu && gpu.memTotal ? (gpu.memUsed / 1024).toFixed(1) + " / " + (gpu.memTotal / 1024).toFixed(0) + " ГБ" : "—"
                }
            }

            SectionTitle { text: "ПРОЦЕСИ" }
            Item {        // список + смуга прокрутки разом: видно 8 рядків, решта гортається
                readonly property int rows: (root.sys.procs || []).length
                width: parent.width
                height: Math.min(rows, 8) * 30
              Flickable {
                id: procFlick
                width: parent.width - 14           // місце для смуги прокрутки — вона не налазить на рядки
                height: parent.height
                contentHeight: procCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
              Column {
                id: procCol
                width: parent.width
                spacing: 2
                Repeater {
                    model: (root.sys.procs || []).length
                    Rectangle {
                        required property int index; readonly property var modelData: root.at(root.sys.procs || [], index)
                        width: procCol.width; height: 28; radius: 8
                        color: pma.containsMouse ? root.cCardHover : "transparent"
                        MouseArea { id: pma; anchors.fill: parent; hoverEnabled: true }
                        // без мишки числа стоять рівно по краю; навів — посуваються й дають місце хрестику
                        property real gap: pma.containsMouse || kma.containsMouse ? 30 : 0
                        Behavior on gap { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
                        Label { x: 8; width: parent.width - 190; anchors.verticalCenter: parent.verticalCenter; text: modelData.name; font.pixelSize: S.px(12) }
                        Label { x: parent.width - 144 - parent.gap; width: 60; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter; text: modelData.cpu.toFixed(1) + "%"; font.pixelSize: S.px(12); color: modelData.cpu > 50 ? root.cWarn : root.cText }
                        Label { x: parent.width - 78 - parent.gap; width: 70; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter; text: modelData.mem + " МБ"; font.pixelSize: S.px(12); color: root.cSub }
                        Icon {
                            anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                            opacity: parent.gap / 30; visible: opacity > 0.05; scale: 0.6 + 0.4 * opacity
                            text: "󰅖"; font.pixelSize: S.px(14); color: root.cWarn
                            MouseArea { id: kma; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.act("kill", ["kill", String(modelData.pid)]) }
                        }
                    }
                }
              }
              }
                ScrollPad { flick: procFlick; color: root.cText; accent: root.cAccent }
            }

            Row {
                spacing: 8
                Btn { icon: "󰄨"; text: "Диспетчер завдань"; primary: true; onClicked: root.sh("setsid -f missioncenter") }
                Btn { icon: "󰒓"; text: "Живлення й сон"; onClicked: { root.mode = ""; Sh.settings(4, "") } }
            }
        }
    }

    // ════════════════════ МЕНЮ ЖИВЛЕННЯ ════════════════════
    PanelWindow {
        id: pwin
        property bool up: false
        Backdrop { id: pbd; settle: Sh.settle; parent: dim; screen: pwin.screen; active: pwin.visible; onReadyChanged: pwin.up = ready }
        readonly property bool on: up && root.mode === "power"
        visible: root.view === "power" && Sh.guarded
        screen: root.screenNow()
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "glass"
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Rectangle {
            id: dim
            anchors.fill: parent
            color: "transparent"
            Liquid { backdrop: pbd; tint: Qt.rgba(0, 0, 0.02, 0.58); r: 0; rim: 0; band: 1; bend: 0; gain: 0.9 }
            opacity: pwin.on ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 220 } }
            focus: pwin.visible
            Keys.onEscapePressed: root.mode = ""
            Keys.onPressed: (e) => {
                const k = e.text.toUpperCase()
                const it = root.powerItems.find(x => x.key === k)
                if (it) { root.power(it); e.accepted = true }
            }
            MouseArea { anchors.fill: parent; onClicked: root.mode = "" }

            Rectangle {
                id: pcard
                anchors.centerIn: parent
                width: prow.implicitWidth + 36
                height: prow.implicitHeight + 74
                radius: 24
                // мінімалістичне темне скло (без кольорових градієнтів)
                color: "transparent"
                Liquid { backdrop: pbd; tint: S.liquid; glow: S.a(S.accent, 0.3); shine: pwin.on; at: Qt.point(pcard.x, pcard.y); band: 28; bend: 52; gain: 0.45 }
                opacity: pwin.on ? 1 : 0
                scale: pwin.on ? 1 : 0.86
                Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }
                Behavior on scale { NumberAnimation { duration: 460; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
                MouseArea { anchors.fill: parent }       // клік по картці не закриває меню

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 18
                    text: root.confirm.length ? "Натисни ще раз, щоб підтвердити" : "Живлення"
                    font.pixelSize: S.px(13)
                    font.letterSpacing: 0.5
                    color: root.confirm.length ? S.warn : root.cSub
                    Behavior on color { ColorAnimation { duration: 160 } }
                }
                Row {
                    id: prow
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 48
                    spacing: 8
                    Repeater {
                        model: root.powerItems
                        Rectangle {
                            id: pbtn
                            required property var modelData
                            required property int index
                            readonly property bool armed: root.confirm === modelData.id
                            readonly property color tint: modelData.danger ? S.warn : S.accent
                            width: 96; height: 100; radius: 16
                            color: armed ? S.a(S.warn, 0.10) : (pm.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                            border.width: armed ? 1 : 0
                            border.color: S.warn
                            Behavior on color { ColorAnimation { duration: 140 } }

                            // поява по черзі
                            opacity: 0
                            transform: Translate { id: ptr; y: 10 }
                            Connections {
                                target: pwin
                                function onVisibleChanged() {
                                    if (pwin.visible) { pbtn.opacity = 0; ptr.y = 10; pin.restart() }
                                }
                            }
                            Component.onCompleted: if (pwin.visible) pin.restart()
                            SequentialAnimation {
                                id: pin
                                PauseAnimation { duration: 40 + pbtn.index * 35 }
                                ParallelAnimation {
                                    NumberAnimation { target: pbtn; property: "opacity"; to: 1; duration: 220; easing.type: Easing.OutQuint }
                                    NumberAnimation { target: ptr; property: "y"; to: 0; duration: 260; easing.type: Easing.OutQuint }
                                }
                            }

                            Icon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 18
                                text: modelData.icon
                                font.pixelSize: S.px(30)
                                color: pm.containsMouse || pbtn.armed ? pbtn.tint : Qt.lighter(pbtn.tint, 1.0)
                                opacity: pm.containsMouse || pbtn.armed ? 1 : 0.8
                                scale: pm.pressed ? 0.9 : (pm.containsMouse ? 1.08 : 1)
                                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutQuint } }
                                Behavior on opacity { NumberAnimation { duration: 140 } }
                            }
                            Label {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 60
                                text: modelData.text
                                font.pixelSize: S.px(12)
                                color: pm.containsMouse || pbtn.armed ? root.cText : root.cSub
                                Behavior on color { ColorAnimation { duration: 140 } }
                            }
                            Label {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 78
                                text: modelData.key
                                font.pixelSize: S.px(9)
                                color: Qt.rgba(1, 1, 1, 0.28)
                            }
                            MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.power(modelData) }
                        }
                    }
                }
            }
        }
    }

    // ════════════════════ КАЛЕНДАР ════════════════════
    SystemClock { id: clk; precision: SystemClock.Seconds }
    Component {
        id: calView
        Column {
            id: cal
            spacing: 12
            readonly property string today: Qt.formatDate(clk.date, "yyyy-MM-dd")
            property int year: Number(today.split("-")[0])
            property int month: Number(today.split("-")[1]) - 1          // 0..11
            property int dir: 0                              // напрям гортання для анімації
            readonly property var monthsUk: ["Січень", "Лютий", "Березень", "Квітень", "Травень", "Червень",
                                             "Липень", "Серпень", "Вересень", "Жовтень", "Листопад", "Грудень"]
            readonly property var monthsGen: ["січня", "лютого", "березня", "квітня", "травня", "червня",
                                              "липня", "серпня", "вересня", "жовтня", "листопада", "грудня"]
            readonly property var daysUk: ["неділя", "понеділок", "вівторок", "середа", "четвер", "пʼятниця", "субота"]
            function shift(d) {
                dir = d
                let m = month + d, y = year
                if (m < 0) { m = 11; y-- } else if (m > 11) { m = 0; y++ }
                month = m; year = y
                slideIn.restart()
            }
            function goToday() { year = clk.date.getFullYear(); month = clk.date.getMonth(); dir = 0; slideIn.restart() }
            // 42 клітинки (6 тижнів), тиждень з понеділка
            readonly property var cells: {
                const first = new Date(year, month, 1)
                const off = (first.getDay() + 6) % 7
                const out = []
                for (let i = 0; i < 42; i++) {
                    const d = new Date(year, month, 1 - off + i)
                    out.push({ d: d.getDate(), cur: d.getMonth() === month, wk: (i % 7) >= 5,
                               today: Qt.formatDate(d, "yyyy-MM-dd") === cal.today })
                }
                return out
            }

            Item {
                width: parent.width; height: 82
                Column {
                    Row {
                        Digits { id: bigT; text: Qt.formatTime(clk.date, "HH:mm"); size: 46 }
                        Digits { anchors.bottom: parent.bottom; anchors.bottomMargin: 5; text: Qt.formatTime(clk.date, ":ss"); size: 24; color: S.accent2 }
                    }
                    Label {
                        text: cal.daysUk[clk.date.getDay()] + ", " + clk.date.getDate() + " " + cal.monthsGen[clk.date.getMonth()] + " " + clk.date.getFullYear()
                        color: root.cSub; font.pixelSize: S.px(13)
                    }
                }
            }

            Item {
                width: parent.width; height: 32
                Label { anchors.verticalCenter: parent.verticalCenter; text: cal.monthsUk[cal.month] + " " + cal.year; font.pixelSize: S.px(15); font.weight: Font.DemiBold }
                Row {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Btn { width: 32; icon: "󰅁"; hint: "Попередній місяць"; onClicked: cal.shift(-1) }
                    Btn { text: "Сьогодні"; onClicked: cal.goToday() }
                    Btn { width: 32; icon: "󰅂"; hint: "Наступний місяць"; onClicked: cal.shift(1) }
                }
            }

            Row {
                Repeater {
                    model: ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Нд"]
                    Label {
                        required property string modelData
                        required property int index
                        width: cal.width / 7; horizontalAlignment: Text.AlignHCenter
                        text: modelData; font.pixelSize: S.px(11); font.weight: Font.DemiBold
                        color: index >= 5 ? S.accent2 : root.cSub
                    }
                }
            }

            Item {
                width: parent.width; height: grid.height
                clip: true
                Grid {
                    id: grid
                    columns: 7
                    // гортання місяця: нова сітка виїжджає збоку й проявляється (одна анімація, без «застрягань»)
                    ParallelAnimation {
                        id: slideIn
                        NumberAnimation { target: grid; property: "x"; from: cal.dir * 36; to: 0; duration: 240; easing.type: Easing.OutQuint }
                        NumberAnimation { target: grid; property: "opacity"; from: cal.dir === 0 ? 0.4 : 0; to: 1; duration: 200; easing.type: Easing.OutQuint }
                    }
                    Repeater {
                        model: cal.cells.length
                        Rectangle {
                            required property int index; readonly property var modelData: root.at(cal.cells, index)
                            width: cal.width / 7; height: 38; color: "transparent"
                            Rectangle {
                                anchors.centerIn: parent; width: 36; height: 36; radius: 18
                                color: modelData.today ? root.cAccent : (dm.containsMouse && modelData.cur ? root.cCardHover : "transparent")
                                Behavior on color { ColorAnimation { duration: 160 } }
                                scale: dm.containsMouse ? 1.1 : 1
                                Behavior on scale { SpringAnimation { spring: 5; damping: 0.26; epsilon: 0.004 } }
                                Glass { rim: 0.7; lens: 5; visible: modelData.today === true }
                            }
                            Label {
                                anchors.centerIn: parent
                                text: modelData.d
                                font.weight: modelData.today ? Font.DemiBold : Font.Medium
                                color: modelData.today ? root.cOnAccent : (!modelData.cur ? Qt.rgba(1, 1, 1, 0.25) : (modelData.wk ? S.accent2 : root.cText))
                            }
                            MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true }
                        }
                    }
                }
            }
        }
    }
}
