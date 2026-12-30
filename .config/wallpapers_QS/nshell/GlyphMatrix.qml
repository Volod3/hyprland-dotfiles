import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Тема Nothing: Glyph Matrix на столі — кругла матриця 25×25 з «іграшками», як на спинці Phone (3).
//  Клік — наступна іграшка · утримати або ПКМ — дія · коліщатко — хвилини таймера, деінде — попередня / наступна.
//  Змійка, малюнок і око слухають курсор. Події (сповіщення, гучність, зарядка, флешка, знімок) на мить з'являються на матриці.
//  Малює лише коли щось змінилося; під відкритими вікнами завмирає.
// ═══════════════════════════════════════════════════════════════════
Scope {
    id: m
    signal glow(string ev)
    readonly property var toys: [
        { id: "clock", n: Tr.t("Годинник"), h: "" }, { id: "battery", n: Tr.t("Батарея"), h: "" }, { id: "music", n: Tr.t("Музика"), h: Tr.t("утримай — пауза") }, { id: "sun", n: Tr.t("Сонце"), h: Tr.t("схід — захід") },
        { id: "moon", n: Tr.t("Місяць"), h: "" }, { id: "watch", n: Tr.t("Секундомір"), h: Tr.t("утримай — старт / стоп") }, { id: "sand", n: Tr.t("Таймер"), h: Tr.t("коліщатко — хвилини, утримай — старт") },
        { id: "bottle", n: Tr.t("Пляшечка"), h: Tr.t("утримай — крутнути") }, { id: "ball", n: Tr.t("Чарівна куля"), h: Tr.t("запитай і утримай") },
        { id: "snake", n: Tr.t("Змійка"), h: Tr.t("веди курсором") }, { id: "dice", n: Tr.t("Кубики"), h: Tr.t("утримай — кинути") }, { id: "rps", n: Tr.t("Камінь, ножиці, папір"), h: Tr.t("утримай — раз, два, три") }, { id: "eye", n: Tr.t("Око"), h: Tr.t("дивиться за тобою") },
        { id: "draw", n: Tr.t("Малюнок"), h: Tr.t("малюй · утримай — оживе") }, { id: "load", n: Tr.t("Процесор"), h: "" } ]
    property int idx: 0
    readonly property string toy: toys[idx].id
    FileView { id: mem; path: S.home + "/.cache/nshell-glyph"; blockLoading: true; printErrors: false }
    Component.onCompleted: { const i = toys.findIndex(t => t.id === mem.text().trim()); if (i > 0) idx = i; enter(); draw() }
    function go(d) { Sh.tool(["sfx", "tap"]); show(toys[(idx + d + toys.length) % toys.length].id) }
    function show(id) { const i = toys.findIndex(t => t.id === id); if (i >= 0) { if (i !== idx) { old = now.slice(); wipe = 0 } idx = i; note = ""; mem.setText(toy); enter(); draw() } }
    property string note: ""
    readonly property var mon: Hyprland.focusedMonitor
    readonly property bool covered: !!mon && !!mon.activeWorkspace && mon.activeWorkspace.toplevels.values.length > 0
    onCoveredChanged: if (!covered) draw()

    // ── екран 25×25: want — що має світитись, now — що світиться (діоди розгоряються й гаснуть м'яко) ──
    property var want: new Array(625).fill(0)
    property var now: new Array(625).fill(0)
    property int frame: 0
    readonly property bool live: !covered && ((toy === "music" && Stat.wave.length > 0) || (toy === "watch" && w0 > 0) || (toy === "sand" && sandEnd > 0) || spinA.running || ballA.running
                                              || toy === "snake" || toy === "eye" || roll > 0 || life || over !== "")
    // перемикання іграшок: нова розкривається колом від центра
    property var old: new Array(625).fill(0)
    property real wipe: 1
    readonly property var rad: Array.from({ length: 625 }, (_, i) => Math.hypot(i % 25 - 12, Math.floor(i / 25) - 12))
    FrameAnimation {
        id: tick
        property int fresh: 0
        property real acc: 0
        property real pt: 0
        running: (m.live || fresh > 0 || m.wipe < 1) && win.visible
        onTriggered: {
            acc += Math.min(0.1, frameTime); if (acc < (Stat.ac ? 0.0065 : 0.020)) return
            const dt = acc; acc = 0; pt += dt
            if (m.live && pt > 0.032) { pt = 0; m.paintToy() }
            if (fresh > 0) fresh--
            if (m.wipe < 1) { m.wipe = Math.min(1, m.wipe + dt / 0.42); fresh = 3 }
            let more = false; const a = m.now, b = m.want, up = 1 - Math.exp(-dt * 20), dn = 1 - Math.exp(-dt * 9.5), R = m.wipe * 13.5, wp = m.wipe < 1
            for (let i = 0; i < 625; i++) {
                let g = b[i]; if (wp) { const r = m.rad[i] - R; g = r > 0 ? m.old[i] : Math.max(g, r > -1.6 ? 0.85 : 0) }
                const d = g - a[i]; if (Math.abs(d) > 0.012) { a[i] += d * (d > 0 ? (wp ? 0.6 : up) : dn); more = true } else a[i] = g }
            if (more) { if (fresh < 2) fresh = 2; m.frame++ }
        }
    }
    function draw() { paintToy(); tick.fresh = 3 }
    function px(x, y, v) { x = Math.round(x); y = Math.round(y); if (x < 0 || y < 0 || x > 24 || y > 24) return; const i = y * 25 + x; if (v > want[i]) want[i] = v }
    readonly property var big: ["01110100011001110101110011000101110", "00100011000010000100001000010001110", "01110100010000100010001000100011111", "11111000100010000010000011000101110", "00010001100101010010111110001000010",
                                "11111100001111000001000011000101110", "00110010001000011110100011000101110", "11111000010001000100010000100001000", "01110100011000101110100011000101110", "01110100011000101111000010001001100"]
    readonly property var small: ["111101101101111", "010110010010111", "111001111100111", "111001111001111", "101101111001001", "111100111001111", "111100111101111", "111001001001001", "111101111101111", "111101111001111"]
    function dig(n, x, y, v) { const s = big[n]; for (let i = 0; i < 35; i++) if (s[i] === "1") px(x + i % 5, y + Math.floor(i / 5), v) }
    function sml(n, x, y, v) { const s = small[n]; for (let i = 0; i < 15; i++) if (s[i] === "1") px(x + i % 3, y + Math.floor(i / 3), v) }
    function two(n, y, v) { dig(Math.floor(n / 10) % 10, 7, y, v); dig(n % 10, 13, y, v) }
    function rim(k, v, back) { for (let i = 0; i < 72; i++) { const a = i / 72 * 2 * Math.PI, q = i / 72 <= k; if (q || back) px(12 + 11.6 * Math.sin(a), 12 - 11.6 * Math.cos(a), q ? v : back) } }

    // ── курсор над матрицею, у клітинках ──
    readonly property bool over_: ma.containsMouse
    readonly property real cx: ma.mouseX / 232 * 25 - 0.5
    readonly property real cy: ma.mouseY / 232 * 25 - 0.5
    function inside(x, y) { return (x - 12) * (x - 12) + (y - 12) * (y - 12) <= 134 }
    function enter() { if (toy === "snake") born(); roll = 0; hand = -1; life = false; loadOn = toy === "load" }
    // змійка: повзе до курсора; сама — до їжі
    property var body: []; property var food: [6, 6]; property int dir: 0; property double stepAt: 0; property double deadAt: 0
    function born() { body = [[12, 14], [11, 14], [10, 14]]; dir = 0; deadAt = 0; feed() }
    function feed() { for (let n = 0; n < 200; n++) { const x = 2 + Math.floor(Math.random() * 21), y = 2 + Math.floor(Math.random() * 21); if ((x - 12) * (x - 12) + (y - 12) * (y - 12) < 100 && !body.some(b => b[0] === x && b[1] === y)) { food = [x, y]; return } } }
    function crawl(t) {
        if (deadAt > 0) { if (t - deadAt > 1100) born(); return }
        if (t - stepAt < Math.max(70, (over_ ? 135 : 170) - body.length * 2)) return
        stepAt = t; const D = [[1, 0], [0, 1], [-1, 0], [0, -1]], h = body[0], to = over_ ? [cx, cy] : food
        const free = d => { const x = h[0] + D[d][0], y = h[1] + D[d][1]; return inside(x, y) && !body.slice(0, -1).some(b => b[0] === x && b[1] === y) }
        const l = [0, 1, 2, 3].filter(d => d !== (dir + 2) % 4).map(d => ({ d: d, k: Math.abs(h[0] + D[d][0] - to[0]) + Math.abs(h[1] + D[d][1] - to[1]) - (d === dir ? 0.3 : 0), ok: free(d) })).filter(q => q.ok).sort((a, b) => a.k - b.k)
        if (!l.length) { deadAt = t; note = Tr.t("довжина ") + body.length; if (over_) Sh.tool(["sfx", "dead:toy2"]); return }
        dir = l[0].d; const n = [h[0] + D[dir][0], h[1] + D[dir][1]], ate = n[0] === food[0] && n[1] === food[1]; body = [n].concat(ate ? body : body.slice(0, -1)); if (ate) { feed(); if (over_) Sh.tool(["sfx", "eat:tap"]) }
        note = over_ ? String(body.length) : ""
    }
    // кубики; камінь, ножиці, папір
    property var dice: [5, 2]; property int hand: -1; property real roll: 0
    NumberAnimation { id: rollA; target: m; property: "roll"; from: 1; to: 0; onFinished: { if (m.toy === "dice") { m.dice = [1 + Math.floor(Math.random() * 6), 1 + Math.floor(Math.random() * 6)]; m.note = String(m.dice[0] + m.dice[1]) } else { m.hand = Math.floor(Math.random() * 3); m.note = [Tr.t("камінь"), Tr.t("ножиці"), Tr.t("папір")][m.hand] } Sh.tool(["sfx", m.toy === "dice" ? "dice:toy2" : "hand:toy2"]); m.draw() } }
    readonly property var pips: [[], [4], [0, 8], [0, 4, 8], [0, 2, 6, 8], [0, 2, 4, 6, 8], [0, 2, 3, 5, 6, 8]]
    readonly property var hands: [["...........", ".##.##.##..", "####.##.###", "####.##.###", "####.##.###", "...........", "########.##", "########.##", "#######.###", ".#########.", "..#######.."],
                                  ["##.......##", "###.....###", ".###...###.", "..###.###..", "...#####...", "....###....", "...#####...", ".####.####.", "##..#.#..##", "##..#.#..##", ".###...###."],
                                  ["..#######..", "..#.....##.", "..#.....###", "..#.......#", "..#.####..#", "..#.......#", "..#.#####.#", "..#.......#", "..#.####..#", "..#.......#", "..#########"]]
    // малюнок: що намальовано; «оживе» — гра «Життя» Конвея
    property var ink: new Array(625).fill(0); property bool life: false; property double lifeAt: 0
    function dot(x, y) { x = Math.round(x); y = Math.round(y); if (!inside(x, y)) return; ink[y * 25 + x] = 1; draw() }
    function evolve(t) { if (t - lifeAt < 130) return; lifeAt = t; const a = ink, b = new Array(625).fill(0); let n = 0
        for (let y = 0; y < 25; y++) for (let x = 0; x < 25; x++) { let c = 0; for (let j = -1; j < 2; j++) for (let i = -1; i < 2; i++) if ((i || j) && x + i >= 0 && x + i < 25 && y + j >= 0 && y + j < 25) c += a[(y + j) * 25 + x + i]; if (inside(x, y) && (c === 3 || c === 2 && a[y * 25 + x])) { b[y * 25 + x] = 1; n++ } }
        ink = b; if (!n) life = false }
    // процесор: 23 останні заміри
    property bool loadOn: false; property var hist: new Array(23).fill(0)
    readonly property bool loadLive: loadOn && !covered
    onLoadLiveChanged: Stat.watchers += loadLive ? 1 : -1
    Component.onDestruction: if (loadLive) Stat.watchers--
    Timer { interval: 1000; repeat: true; running: m.loadLive; onTriggered: { m.hist = m.hist.slice(1).concat([Stat.cpu]); m.note = Stat.cpu + " %" + (Stat.temp ? " · " + Stat.temp + "°" : ""); m.draw() } }
    // око
    property real ex: 0; property real ey: 0; property real tx: 0; property real ty: 0; property double lookAt: 0; property double blinkAt: 0
    // ── події поверх іграшки ──
    property string over: ""; property real lvl: 0; property double overAt: 0
    readonly property var icons: ({ notify: ["....###....", "...#####...", "..#######..", "..#######..", "..#######..", "..#######..", ".#########.", "###########", "...........", "....###....", "...........",],
        plug: ["......##...", ".....##....", "....##.....", "...##......", "..########.", ".########..", "......##...", ".....##....", "....##.....", "...##......", "..........."],
        usb: ["....###....", "....#.#....", "...#####...", "..#######..", "..#######..", "..#######..", "..#######..", "...#####...", ".....#.....", ".....#.....", ".....#....."],
        shot: ["...........", "....###....", ".#########.", "###########", "###.....###", "##..###..##", "##..###..##", "##..###..##", "###.....###", ".#########.", "..........."],
        alert: [".....#.....", "....###....", "....###....", "....###....", "....###....", "....###....", ".....#.....", ".....#.....", "...........", "....###....", ".....#....."] })
    function event(ev) { const o = ({ notify: "notify", error: "alert", critical: "alert", plug: "plug", unplug: "plug", "usb-in": "usb", "usb-out": "usb", screenshot: "shot" })[ev]; if (!o || covered) return; if (over === "") { old = now.slice(); wipe = 0 } over = o; overAt = Date.now(); overT.interval = 1700; overT.restart(); draw() }
    function meter(v) { if (covered) return; lvl = v; over = "level"; overAt = Date.now(); overT.interval = 1100; overT.restart(); draw() }
    Timer { id: overT; onTriggered: { m.old = m.now.slice(); m.wipe = 0; m.over = ""; m.draw() } }
    function icon(l, x0, y0, v) { for (let y = 0; y < l.length; y++) for (let x = 0; x < l[y].length; x++) if (l[y][x] === "#") px(x0 + x, y0 + y, v) }

    // ── стан іграшок ──
    property double w0: 0; property double wSum: 0             // секундомір
    property int sandMin: 5; property double sandEnd: 0; property double sandLen: 1
    property real ang: 0.6; property real shake: 0; property int answer: -1
    NumberAnimation { id: spinA; target: m; property: "ang"; duration: 3600; easing.type: Easing.OutCubic; onFinished: { m.draw(); Sh.tool(["sfx", "land:toy2"]) } }
    SequentialAnimation { id: ballA; NumberAnimation { target: m; property: "shake"; from: 0; to: 1; duration: 1300 } ScriptAction { script: { m.answer = Math.floor(Math.random() * 5); m.draw(); Sh.tool(["sfx", "answer:toy2"]) } } }
    onSandEndChanged: if (sandEnd > 0) ring.restart(); else ring.stop()
    Timer { id: ring; interval: Math.max(1, m.sandEnd - Date.now()); onTriggered: { m.sandEnd = 0; m.show("sand"); Sh.tool(["sfx", "done:critical"]); Quickshell.execDetached(["notify-send", "-a", Tr.t("Таймер"), Tr.t("Час вийшов"), m.sandMin + Tr.t(" хв минуло")]) } }
    function act() {
        if (toy === "watch") { if (w0 > 0) { wSum += Date.now() - w0; w0 = 0 } else if (wSum > 0 && note === Tr.t("стоп")) { wSum = 0; note = "" } else w0 = Date.now(); note = w0 > 0 ? "" : wSum > 0 ? Tr.t("стоп") : ""; Sh.tool(["sfx", w0 > 0 ? "rec:toy" : "stop:toy2"]) }
        else if (toy === "sand") { if (sandEnd > 0) { sandEnd = 0; Sh.tool(["sfx", "stop:toy2"]) } else { sandLen = sandMin * 60000; sandEnd = Date.now() + sandLen; Sh.tool(["sfx", "set:toy"]) } }
        else if (toy === "bottle") { if (!spinA.running) { spinA.from = ang % (2 * Math.PI); spinA.to = spinA.from + 2 * Math.PI * (4 + Math.random() * 3); spinA.start(); Sh.tool(["sfx", "spin:toy2"]) } }
        else if (toy === "ball") { if (!ballA.running) { answer = -1; ballA.start(); Sh.tool(["sfx", "shake:toy"]) } }
        else if (toy === "dice" || toy === "rps") { if (!rollA.running) { note = ""; hand = -1; rollA.duration = toy === "dice" ? 1100 : 1800; rollA.start(); Sh.tool(["sfx", "roll:toy2"]) } }
        else if (toy === "draw") { if (life) { life = false; ink = new Array(625).fill(0); Sh.tool(["sfx", "wipe:toy2"]) } else if (ink.some(v => v)) { life = true; Sh.tool(["sfx", "life:toy"]) } }
        else if (toy === "snake") { born(); Sh.tool(["sfx", "born:toy"]) }
        else if (toy === "music") { const p = Stat.player; if (p && p.canTogglePlaying) p.togglePlaying() }
        else { go(1); return }
        draw()
    }
    SystemClock { id: clk; precision: m.toy === "clock" && !m.covered ? SystemClock.Seconds : SystemClock.Minutes; onDateChanged: if (["clock", "sun", "moon"].includes(m.toy)) m.draw() }
    Connections { target: Stat; function onPctChanged() { if (m.toy === "battery") m.draw() } function onAcChanged() { if (m.toy === "battery") m.draw() } function onWaveChanged() { if (m.toy === "music" && !Stat.wave.length) m.draw() } }

    function paintToy() {
        want = new Array(625).fill(0); const d = clk.date, t = Date.now()
        if (over === "level") { rim(lvl, 1, 0.08); const p = Math.round(lvl * 100); if (p > 99) { sml(1, 7, 10, 1); sml(0, 11, 10, 1); sml(0, 15, 10, 1) } else two(p, 9, 1); return }
        if (over !== "") { const u = (t - overAt) / 1000, sw = over === "notify" ? Math.round(1.4 * Math.sin(u * 16) * Math.max(0, 1 - u)) : 0; icon(icons[over], 7 + sw, 7, over === "alert" ? 0.45 + 0.55 * Math.abs(Math.cos(u * 7)) : 1); rim(Math.min(1, u * 1.6), over === "alert" ? 0.2 : 0.35, 0); return }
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
            note = answer < 0 ? (ballA.running ? "…" : "") : [Tr.t("так"), Tr.t("певно, так"), Tr.t("ні"), Tr.t("навряд чи"), Tr.t("спитай пізніше")][answer]
        } else if (toy === "snake") {
            crawl(t); rim(1, 0.07, 0); const dead = deadAt > 0, bl = dead ? 0.3 + 0.7 * Math.abs(Math.cos((t - deadAt) / 110)) : 1
            for (let i = body.length - 1; i >= 0; i--) px(body[i][0], body[i][1], bl * (i ? Math.max(0.28, 0.80 - i * 0.045) : 1)); if (!dead) px(food[0], food[1], 0.55 + 0.45 * Math.sin(t / 160))
        } else if (toy === "dice") {
            for (let k = 0; k < 2; k++) { const j = roll > 0 ? Math.round(Math.abs(Math.sin(roll * roll * 14 + k)) * 5 * roll) : 0, x0 = k ? 13 : 3, y0 = 8 - j, v = roll > 0 ? 1 + Math.floor(Math.random() * 6) : dice[k]
                for (let i = 1; i < 8; i++) { px(x0 + i, y0, 0.32); px(x0 + i, y0 + 8, 0.32); px(x0, y0 + i, 0.32); px(x0 + 8, y0 + i, 0.32) } for (const q of pips[v]) px(x0 + 2 + (q % 3) * 2, y0 + 2 + Math.floor(q / 3) * 2, 1) }
        } else if (toy === "rps") {
            rim(1, 0.12, 0); if (roll > 0) { const u = (1 - roll) * 3, n = Math.min(2, Math.floor(u)); rim(u % 1, 0.7, 0.1); dig(3 - n, 10, 9, 1) } else if (hand >= 0) icon(hands[hand], 7, 7, 1); else for (let i = 0; i < 3; i++) sml([3, 2, 1][i], 6 + i * 5, 10, 1 - i * 0.28)
        } else if (toy === "eye") {
            if (over_) { const a = cx - 12, b = cy - 12, l = Math.max(1, Math.hypot(a, b) / 4.6); tx = a / l; ty = b / l * 0.62 } else if (t > lookAt) { lookAt = t + 900 + Math.random() * 2600; const a = Math.random() * 6.28, r = Math.random() * 4.6; tx = r * Math.cos(a); ty = r * 0.55 * Math.sin(a) }
            ex += (tx - ex) * 0.28; ey += (ty - ey) * 0.28; if (t > blinkAt + 260) blinkAt = t + 1600 + Math.random() * 3800
            const op = t > blinkAt ? Math.abs((t - blinkAt) / 130 - 1) : 1
            for (let x = 0; x < 25; x++) { const u = (x - 12) / 11.4; if (Math.abs(u) > 1) continue; const h = 7.4 * Math.pow(1 - u * u, 0.72) * Math.max(0.03, op); px(x, 12 - h, 0.9); px(x, 12 + h, 0.55)
                for (let y = Math.ceil(12 - h); y <= 12 + h; y++) { const r = Math.hypot(x - 12 - ex, y - 12 - ey); if (r < 4.4) px(x, y, r < 1.7 ? 0 : r < 3.3 ? 0.42 : 0.95); if (Math.abs(x - 11 - ex + 0.6) < 0.7 && Math.abs(y - 10.6 - ey) < 0.7) px(x, y, 1) } }
        } else if (toy === "draw") {
            if (life) evolve(t); rim(1, 0.10, 0); let any = false; for (let i = 0; i < 625; i++) if (ink[i]) { want[i] = 1; any = true }
            if (!any) { for (let i = 0; i < 9; i++) { px(8 + i, 16 - i, 0.30); px(9 + i, 16 - i, 0.30) } px(7, 17, 0.55); px(8, 17, 0.4); px(7, 16, 0.4) }
        } else if (toy === "load") {
            for (let i = 0; i < 23; i++) { const x = 1 + i, w = Math.sqrt(Math.max(0, 134 - (x - 12) * (x - 12))), base = Math.floor(12 + Math.min(w, 9)), h = hist[i] / 100 * 11; for (let y = 0; y <= h; y++) px(x, base - y, 0.25 + 0.55 * y / 11 + (i === 22 ? 0.2 : 0)); px(x, base - Math.round(h), i > 19 ? 1 : 0.8) }
            const c = Math.min(99, Stat.cpu); sml(Math.floor(c / 10), 9, 3, 1); sml(c % 10, 13, 3, 1)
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
                property bool drew: false
                property bool held: false
                property real x0: 0; property real y0: 0
                onPressed: e => { x0 = e.x; y0 = e.y; drew = false; held = false }
                onPositionChanged: e => { if (!pressed || held || m.toy !== "draw" || !drew && Math.hypot(e.x - x0, e.y - y0) < 8) return
                                          if (!drew) { drew = true; m.life = false }
                                          const n = Math.ceil(Math.hypot(e.x - x0, e.y - y0) / 5); for (let i = 0; i <= n; i++) m.dot((x0 + (e.x - x0) * i / Math.max(1, n)) / 232 * 25 - 0.5, (y0 + (e.y - y0) * i / Math.max(1, n)) / 232 * 25 - 0.5); x0 = e.x; y0 = e.y }
                onClicked: e => { if (drew || held) return; if (e.button === Qt.RightButton) m.act(); else m.go(1) }
                onPressAndHold: e => { if (e.button === Qt.LeftButton && !drew) { held = true; m.act() } }
                onWheel: w => { acc += w.angleDelta.y; if (Math.abs(acc) < 110) return; const s = acc > 0 ? 1 : -1; acc = 0
                                if (m.toy === "sand" && m.sandEnd === 0) { m.sandMin = Math.max(1, Math.min(60, m.sandMin + s)); m.draw() } else m.go(-s) }
            }
        }
        Column {
            anchors.horizontalCenter: parent.horizontalCenter; y: 244; spacing: 1
            T { anchors.horizontalCenter: parent.horizontalCenter; text: m.note !== "" ? m.note : m.toys[m.idx].n; font.pixelSize: S.px(13); font.weight: Font.DemiBold; opacity: ma.containsMouse || m.note !== "" ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 240 } } }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: m.toys[m.idx].h || Tr.t("клік — далі"); color: S.sub; font.pixelSize: S.px(11); opacity: ma.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 240 } } }
        }
    }
}
