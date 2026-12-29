import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Тема Nothing: Glyph Matrix на столі — кругла матриця 25×25 з «іграшками», як на спинці Phone (3).
//  Клік — наступна іграшка · утримати або ПКМ — дія · коліщатко — хвилини таймера, деінде — попередня / наступна.
//  Малює лише коли щось змінилося; під відкритими вікнами завмирає.
// ═══════════════════════════════════════════════════════════════════
Scope {
    id: m
    signal glow(string ev)
    readonly property var toys: [
        { id: "clock", n: "Годинник", h: "" }, { id: "battery", n: "Батарея", h: "" }, { id: "music", n: "Музика", h: "утримай — пауза" }, { id: "sun", n: "Сонце", h: "схід — захід" },
        { id: "moon", n: "Місяць", h: "" }, { id: "watch", n: "Секундомір", h: "утримай — старт / стоп" }, { id: "sand", n: "Таймер", h: "коліщатко — хвилини, утримай — старт" },
        { id: "bottle", n: "Пляшечка", h: "утримай — крутнути" }, { id: "ball", n: "Чарівна куля", h: "запитай і утримай" } ]
    property int idx: 0
    readonly property string toy: toys[idx].id
    FileView { id: mem; path: S.home + "/.cache/nshell-glyph"; blockLoading: true; printErrors: false }
    Component.onCompleted: { const i = toys.findIndex(t => t.id === mem.text().trim()); if (i > 0) idx = i; draw() }
    function go(d) { idx = (idx + d + toys.length) % toys.length; mem.setText(toy); note = ""; Sh.tool(["sfx", "tap"]); draw() }
    function show(id) { const i = toys.findIndex(t => t.id === id); if (i >= 0) { idx = i; note = ""; draw() } }
    property string note: ""
    readonly property var mon: Hyprland.focusedMonitor
    readonly property bool covered: !!mon && !!mon.activeWorkspace && mon.activeWorkspace.toplevels.values.length > 0
    onCoveredChanged: if (!covered) draw()

    // ── екран 25×25: want — що має світитись, now — що світиться (діоди розгоряються й гаснуть м'яко) ──
    property var want: new Array(625).fill(0)
    property var now: new Array(625).fill(0)
    property int frame: 0
    readonly property bool live: !covered && ((toy === "music" && Stat.wave.length > 0) || (toy === "watch" && w0 > 0) || (toy === "sand" && sandEnd > 0) || spinA.running || ballA.running)
    Timer { id: tick; interval: 40; repeat: true; running: m.live || fresh > 0
            property int fresh: 0
            onTriggered: { if (m.live) m.paintToy(); if (fresh > 0) fresh--
                let more = false; const a = m.now, b = m.want
                for (let i = 0; i < 625; i++) { const d = b[i] - a[i]; if (Math.abs(d) > 0.012) { a[i] += d * (d > 0 ? 0.55 : 0.32); more = true } else a[i] = b[i] }
                if (more) { if (fresh < 2) fresh = 2; m.frame++ } } }
    function draw() { paintToy(); tick.fresh = 3 }
    function px(x, y, v) { x = Math.round(x); y = Math.round(y); if (x < 0 || y < 0 || x > 24 || y > 24) return; const i = y * 25 + x; if (v > want[i]) want[i] = v }
    readonly property var big: ["01110100011001110101110011000101110", "00100011000010000100001000010001110", "01110100010000100010001000100011111", "11111000100010000010000011000101110", "00010001100101010010111110001000010",
                                "11111100001111000001000011000101110", "00110010001000011110100011000101110", "11111000010001000100010000100001000", "01110100011000101110100011000101110", "01110100011000101111000010001001100"]
    readonly property var small: ["111101101101111", "010110010010111", "111001111100111", "111001111001111", "101101111001001", "111100111001111", "111100111101111", "111001001001001", "111101111101111", "111101111001111"]
    function dig(n, x, y, v) { const s = big[n]; for (let i = 0; i < 35; i++) if (s[i] === "1") px(x + i % 5, y + Math.floor(i / 5), v) }
    function sml(n, x, y, v) { const s = small[n]; for (let i = 0; i < 15; i++) if (s[i] === "1") px(x + i % 3, y + Math.floor(i / 3), v) }
    function two(n, y, v) { dig(Math.floor(n / 10) % 10, 7, y, v); dig(n % 10, 13, y, v) }
    function rim(k, v, back) { for (let i = 0; i < 72; i++) { const a = i / 72 * 2 * Math.PI, q = i / 72 <= k; if (q || back) px(12 + 11.6 * Math.sin(a), 12 - 11.6 * Math.cos(a), q ? v : back) } }

    // ── стан іграшок ──
    property double w0: 0; property double wSum: 0             // секундомір
    property int sandMin: 5; property double sandEnd: 0; property double sandLen: 1
    property real ang: 0.6; property real shake: 0; property int answer: -1
    NumberAnimation { id: spinA; target: m; property: "ang"; duration: 3600; easing.type: Easing.OutCubic; onFinished: { m.draw(); Sh.tool(["sfx", "usb-in"]) } }
    SequentialAnimation { id: ballA; NumberAnimation { target: m; property: "shake"; from: 0; to: 1; duration: 1300 } ScriptAction { script: { m.answer = Math.floor(Math.random() * 5); m.draw(); Sh.tool(["sfx", "notify"]) } } }
    onSandEndChanged: if (sandEnd > 0) ring.restart(); else ring.stop()
    Timer { id: ring; interval: Math.max(1, m.sandEnd - Date.now()); onTriggered: { m.sandEnd = 0; m.show("sand"); Sh.tool(["sfx", "critical"]); Quickshell.execDetached(["notify-send", "-a", "Таймер", "Час вийшов", m.sandMin + " хв минуло"]) } }
    function act() {
        if (toy === "watch") { if (w0 > 0) { wSum += Date.now() - w0; w0 = 0 } else if (wSum > 0 && note === "стоп") { wSum = 0; note = "" } else w0 = Date.now(); note = w0 > 0 ? "" : wSum > 0 ? "стоп" : ""; Sh.tool(["sfx", w0 > 0 ? "usb-in" : "usb-out"]) }
        else if (toy === "sand") { if (sandEnd > 0) { sandEnd = 0; Sh.tool(["sfx", "usb-out"]) } else { sandLen = sandMin * 60000; sandEnd = Date.now() + sandLen; Sh.tool(["sfx", "usb-in"]) } }
        else if (toy === "bottle") { if (!spinA.running) { spinA.from = ang % (2 * Math.PI); spinA.to = spinA.from + 2 * Math.PI * (4 + Math.random() * 3); spinA.start(); Sh.tool(["sfx", "game-off"]) } }
        else if (toy === "ball") { if (!ballA.running) { answer = -1; ballA.start() } }
        else if (toy === "music") { const p = Stat.player; if (p && p.canTogglePlaying) p.togglePlaying() }
        else { go(1); return }
        draw()
    }
    SystemClock { id: clk; precision: m.toy === "clock" && !m.covered ? SystemClock.Seconds : SystemClock.Minutes; onDateChanged: if (["clock", "sun", "moon"].includes(m.toy)) m.draw() }
    Connections { target: Stat; function onPctChanged() { if (m.toy === "battery") m.draw() } function onAcChanged() { if (m.toy === "battery") m.draw() } function onWaveChanged() { if (m.toy === "music" && !Stat.wave.length) m.draw() } }

    function paintToy() {
        want = new Array(625).fill(0); const d = clk.date, t = Date.now()
        if (toy === "clock") {
            two(d.getHours(), 4, 1); two(d.getMinutes(), 14, 0.62)
            const a = d.getSeconds() / 60 * 2 * Math.PI; for (let i = 0; i < 5; i++) px(12 + 11.6 * Math.sin(a - i * 0.085), 12 - 11.6 * Math.cos(a - i * 0.085), 0.9 - i * 0.19)
        } else if (toy === "battery") {
            const p = Stat.pct; rim(p / 100, 0.85, 0.06)
            if (p > 99) { sml(1, 7, 8, 1); sml(0, 11, 8, 1); sml(0, 15, 8, 1) } else two(p, 6, 1)
            if (Stat.ac) for (const [x, y] of [[13, 15], [12, 16], [11, 17], [12, 17], [13, 17], [12, 18], [11, 19]]) px(x, y, 0.8); else for (let x = 9; x < 16; x++) px(x, 17, 0.35)
        } else if (toy === "music") {
            const w = Stat.wave
            if (!w.length) { for (let x = 9; x < 17; x++) { px(x, 6, 0.9); px(x, 7, 0.9) } for (let y = 6; y < 17; y++) { px(9, y, 0.9); px(16, y, 0.9) } for (const x of [6, 13]) for (let k = 0; k < 3; k++) { px(x + k, 15, k ? 0.9 : 0.4); px(x + k, 16, 0.9); px(x + k, 17, k < 2 ? 0.9 : 0.4) } }
            else for (let x = 0; x < 25; x++) { const i = Math.min(13, Math.abs(x - 12) + (x > 12 ? 1 : 0)), h = Math.sqrt(Math.max(0, 1 - Math.pow((x - 12) / 12.6, 2))) * 11 * Math.min(1, (w[i] || 0) / 100); for (let y = 0; y <= h; y++) { px(x, 12 - y, 1 - y / 14); px(x, 12 + y, 1 - y / 14) } }
        } else if (toy === "sun") {
            // схід і захід для 50° пн. ш., 30.5° сх. д. — досить точно для України
            const n = Math.floor((d - new Date(d.getFullYear(), 0, 0)) / 864e5), dec = -0.4093 * Math.cos(2 * Math.PI / 365 * (n + 10)), B = 2 * Math.PI * (n - 81) / 364
            const eq = 9.87 * Math.sin(2 * B) - 7.53 * Math.cos(B) - 1.5 * Math.sin(B), noon = 12 - 30.5 / 15 - d.getTimezoneOffset() / 60 - eq / 60, half = Math.acos(Math.max(-1, Math.min(1, -Math.tan(0.8727) * Math.tan(dec)))) * 12 / Math.PI
            const h = d.getHours() + d.getMinutes() / 60, k = (h - noon) / 12 * Math.PI
            for (let x = 1; x < 24; x++) { const kk = (x - 12) / 12 * Math.PI, e = Math.cos(kk) * Math.cos(dec) * 0.643 + Math.sin(dec) * 0.766; px(x, 13 - e * 9.5, 0.22) }
            for (let x = 0; x < 25; x++) px(x, 13, 0.45)
            const e = Math.cos(k) * Math.cos(dec) * 0.643 + Math.sin(dec) * 0.766, sx = 12 + k / Math.PI * 12, sy = 13 - e * 9.5
            for (let y = -2; y <= 2; y++) for (let x = -2; x <= 2; x++) if (x * x + y * y < 6) px(sx + x, sy + y, e > 0 ? 1 : 0.4)
            const u = h < noon - half || h > noon + half ? noon - half : noon + half, H = (Math.floor(u) + 24) % 24, M = Math.floor((u - Math.floor(u)) * 60)
            const ty = e > 0 ? 16 : 4                                   // вдень — коли зайде, вночі — коли зійде
            sml(Math.floor(H / 10), 4, ty, 0.8); sml(H % 10, 8, ty, 0.8); px(12, ty + 1, 0.8); px(12, ty + 3, 0.8); sml(Math.floor(M / 10), 14, ty, 0.8); sml(M % 10, 18, ty, 0.8)
        } else if (toy === "moon") {
            const ph = ((t / 864e5 - 10962.76) / 29.530588) % 1, c = Math.cos(2 * Math.PI * ph)
            for (let y = -9; y <= 9; y++) for (let x = -9; x <= 9; x++) { if (x * x + y * y > 84) continue
                const w = Math.sqrt(84 - y * y), q = x / w, day = ph < 0.5 ? q > c : q < -c, crater = ((x * 7 + y * 13 + x * y) % 11 + 11) % 11 < 2
                px(12 + x, 12 + y, day ? (crater ? 0.55 : 0.95) : 0.10) }
        } else if (toy === "watch") {
            const s = (wSum + (w0 > 0 ? t - w0 : 0)) / 1000; two(Math.floor(s / 60) % 100, 4, s >= 60 ? 1 : 0.35); two(Math.floor(s) % 60, 14, 1); rim(s % 1, w0 > 0 ? 0.6 : 0, 0.05)
        } else if (toy === "sand") {
            const run = sandEnd > 0, k = run ? Math.max(0, (sandEnd - t) / sandLen) : 1
            if (!run) { two(sandMin, 9, 1); rim(sandMin / 60, 0.7, 0.05) }
            else {
                const up = [], dn = []
                for (let y = 0; y < 8; y++) { const w = 7 - y; for (let x = -w; x <= w; x++) { up.push([12 + x, 4 + y]); dn.push([12 + x, 20 - y]) } }
                for (let i = 0; i <= 8; i++) { px(4 + i, 3 + i, 0.35); px(20 - i, 3 + i, 0.35); px(4 + i, 21 - i, 0.35); px(20 - i, 21 - i, 0.35) }
                const n = up.length, l = Math.ceil(n * k); up.sort((a, b) => b[1] - a[1] || Math.abs(a[0] - 12) - Math.abs(b[0] - 12)); dn.sort((a, b) => b[1] - a[1] || Math.abs(a[0] - 12) - Math.abs(b[0] - 12))
                for (let i = 0; i < l; i++) px(up[i][0], up[i][1], 0.85); for (let i = 0; i < n - l; i++) px(dn[i][0], dn[i][1], 0.85)
                px(12, 12 + Math.floor(t / 90) % 8, 1)
                const left = Math.ceil((sandEnd - t) / 1000); note = Math.floor(left / 60) + ":" + String(left % 60).padStart(2, "0")
            }
        } else if (toy === "bottle") {
            const s = Math.sin(ang), c = -Math.cos(ang)
            for (let i = -8; i <= 9.5; i += 0.5) { const w = i < 2 ? 2.4 : i < 4.5 ? 2.4 - (i - 2) * 0.6 : 0.9; for (let j = -w; j <= w; j += 0.5) px(12 + s * i - c * j, 12 + c * i + s * j, i > 8 ? 1 : i < 2 ? 0.55 : 0.8) }
            rim(1, 0.10, 0)
        } else if (toy === "ball") {
            const j = ballA.running ? Math.round(Math.sin(shake * 60) * 2 * (1 - shake)) : 0
            rim(1, 0.18, 0)
            if (answer < 0) { for (const [x, y] of [[10, 7], [11, 6], [12, 6], [13, 6], [14, 7], [14, 8], [14, 9], [13, 10], [12, 11], [12, 12], [12, 13], [12, 16]]) { px(x + j, y, 1); px(x + j + 1, y, 0.5) } }
            else if (answer < 2) { for (let i = 0; i < 4; i++) { px(6 + i, 12 + i, 1); px(6 + i, 13 + i, 0.6) } for (let i = 0; i < 9; i++) { px(10 + i, 15 - i, 1); px(10 + i, 16 - i, 0.6) } }
            else if (answer < 4) { for (let i = -5; i <= 5; i++) { px(12 + i, 12 + i, 1); px(12 + i, 12 - i, 1) } }
            else for (const x of [7, 12, 17]) { px(x, 12, 1); px(x, 11, 0.6); px(x + 1, 12, 0.6); px(x + 1, 11, 0.6) }
            note = answer < 0 ? (ballA.running ? "…" : "") : ["так", "певно, так", "ні", "навряд чи", "спитай пізніше"][answer]
        }
    }

    PanelWindow {
        id: win
        screen: Sh.screen; color: "transparent"; exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom; WlrLayershell.namespace: "glass-matrix"
        anchors { right: true; bottom: true }
        margins { right: 72; bottom: 112 }
        implicitWidth: 300; implicitHeight: 292
        mask: Region { item: hit; shape: RegionShape.Ellipse }
        Item { id: hit; x: disc.x; y: disc.y; width: disc.width; height: disc.height }      // окремо від disc: той при появі масштабується з нуля
        Canvas {
            id: cv; width: 25; height: 25; renderTarget: Canvas.Image; renderStrategy: Canvas.Immediate
            property int f: m.frame
            onFChanged: requestPaint()
            onPaint: { const c = getContext("2d"); c.clearRect(0, 0, 25, 25); c.fillStyle = "#000000"; c.fillRect(0, 0, 25, 25); const a = m.now
                       for (let i = 0; i < 625; i++) if (a[i] > 0.01) { const v = Math.min(255, Math.round(a[i] * 255)); c.fillStyle = "rgb(" + v + "," + v + "," + v + ")"; c.fillRect(i % 25, Math.floor(i / 25), 1, 1) } }
        }
        ShaderEffectSource { id: ses; sourceItem: cv; hideSource: true; smooth: false; textureSize: Qt.size(25, 25); visible: false }
        Item {
            id: disc
            width: 232; height: 232; x: (parent.width - width) / 2; y: 6
            property real pop: 0
            scale: pop * (ma.pressed ? 0.965 : 1)
            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
            Component.onCompleted: pop = 1
            ShaderEffect { anchors.fill: parent; property variant src: ses; property real px: width; property real hov: ma.containsMouse ? 1 : 0; property color tint: S.text
                           Behavior on hov { NumberAnimation { duration: 220 } }
                           fragmentShader: Qt.resolvedUrl("matrix.frag.qsb") }
            MouseArea {
                id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
                property real acc: 0
                pressAndHoldInterval: 380
                onClicked: e => e.button === Qt.RightButton ? m.act() : m.go(1)
                onPressAndHold: e => { if (e.button === Qt.LeftButton) m.act() }
                onWheel: w => { acc += w.angleDelta.y; if (Math.abs(acc) < 110) return; const s = acc > 0 ? 1 : -1; acc = 0
                                if (m.toy === "sand" && m.sandEnd === 0) { m.sandMin = Math.max(1, Math.min(60, m.sandMin + s)); m.draw() } else m.go(-s) }
            }
        }
        Column {
            anchors.horizontalCenter: parent.horizontalCenter; y: 244; spacing: 1
            T { anchors.horizontalCenter: parent.horizontalCenter; text: m.note !== "" ? m.note : m.toys[m.idx].n; font.pixelSize: S.px(13); font.weight: Font.DemiBold; opacity: ma.containsMouse || m.note !== "" ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 240 } } }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: m.toys[m.idx].h || "клік — далі"; color: S.sub; font.pixelSize: S.px(11); opacity: ma.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 240 } } }
        }
    }
}
