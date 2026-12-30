import Quickshell
import Quickshell.Io
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Прилад теми на столі: одна річ, у якій живе кілька «іграшок» (як Glyph Matrix у Nothing, але зі свого світу).
//  Клік — наступна · утримати або ПКМ — дія · коліщатко — своє в кожної · потягнути за скло — струснути.
//  Малює шейдер теми (globe / crt / port); час, відповіді й підписи — текст поверх (items). Рухається з частотою екрана, лише поки стіл видно.
// ═══════════════════════════════════════════════════════════════════
Scope {
    id: g
    property string key: "toy"
    property var toys: []                       // { id, n: назва, h: підказка дії }
    property url shader
    property Item tex: null                     // текстура шейдера (binding 1), якщо треба
    property real w: 300
    property real h: 316                        // поле шейдера; під ним — рядок підпису
    property real defDx: 0
    property real defDy: 0
    property real foot: 40                      // місце під підписом
    property bool clickAct: false               // клік — дія іграшки, а не «наступна» (коли є свої вкладки)
    property bool free: false                   // іграшка сама ловить мишку (її елементи лежать у items)
    property bool caption: true
    property var hot: [0, 0, 0, 0, 0]           // активна зона: x, y, ширина, висота, радіус
    default property alias items: over.data
    signal acted(string id)
    signal wheeled(string id, int d)
    signal shaken(real e)
    signal event(string ev)

    property int idx: 0
    property int was: 0
    readonly property string toy: toys.length ? toys[idx].id : ""
    property string note: ""                    // живий підпис замість назви
    readonly property bool live: win.live
    readonly property bool hover: ma.containsMouse || g.free && win.hover
    readonly property alias mouseX: fx.mx       // у полі шейдера
    readonly property alias mouseY: fx.my
    readonly property real rawX: ma.mouseX + ma.x
    readonly property bool down: ma.pressed
    FileView { id: mem; path: S.home + "/.cache/nshell-" + g.key; blockLoading: true; printErrors: false }
    Component.onCompleted: { const i = toys.findIndex(t => t.id === mem.text().trim()); if (i > 0) { idx = i; was = i } }
    function go(d) { show(toys[(idx + d + toys.length) % toys.length].id); Sh.tool(["sfx", "tab:toy"]) }
    function show(id) { const i = toys.findIndex(t => t.id === id); if (i < 0 || i === idx) return; was = idx; idx = i; note = ""; fx.seed = Math.random(); mix.restart(); mem.setText(id) }
    function flash() { fx.seed = Math.random(); actA.restart() }
    function act() {
        if (toy === "timer") { if (end > 0) { end = 0; note = ""; Sh.tool(["sfx", "timer-off:toy"]) } else { len = mins * 60000; end = Date.now() + len; Sh.tool(["sfx", "timer-on:toy"]) } return }
        if (toy === "music" && !clickAct) { const p = Stat.player; if (p && p.canTogglePlaying) p.togglePlaying(); return }
        acted(toy)
    }
    NumberAnimation { id: mix; target: fx; property: "k"; from: 0; to: 1; duration: 900; easing.type: Easing.InOutQuad }
    NumberAnimation { id: actA; target: fx; property: "act"; from: 1; to: 0; duration: g.actMs }
    property int actMs: 1400
    readonly property alias k: fx.k
    readonly property alias pulse: fx.act

    property bool ipc: false                    // після зміни теми старий прилад ще мить живий — ім'я «toy» беремо, коли воно вільне
    Timer { interval: 1500; running: true; onTriggered: g.ipc = true }
    IpcHandler { enabled: g.ipc; target: "toy"; function pick(id: string): void { g.show(id) } function next(): void { g.go(1) } function act(): void { g.act() } function shake(): void { g.shake(0.8) } }
    // ── таймер (спільний): коліщатко — хвилини, дія — старт / стоп ──
    property int mins: 5
    property double end: 0
    property double len: 1
    property real left: 0                       // мс
    readonly property real tim: end > 0 ? 1 - left / len : -1
    readonly property string leftText: { const s = Math.ceil((end > 0 ? left : mins * 60000) / 1000); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") }
    onEndChanged: { left = Math.max(0, end - Date.now()); if (end > 0) ring.restart(); else ring.stop() }
    Timer { id: ring; interval: Math.max(1, g.end - Date.now()); onTriggered: { g.end = 0; g.show("timer"); g.flash(); Sh.tool(["sfx", "critical"]); Quickshell.execDetached(["notify-send", "-a", Tr.t("Таймер"), Tr.t("Час вийшов"), g.mins + Tr.t(" хв минуло")]) } }

    // ── справжнє небо: фаза місяця, сонце (50° пн. ш., 30.5° сх. д. — для України вистачає) ──
    SystemClock { id: clk; precision: g.toy === "clock" && g.live ? SystemClock.Seconds : SystemClock.Minutes }
    readonly property date now: clk.date
    property real dayShift: 0                   // «Місяць»: прокрутити на стільки днів
    readonly property real phase: (((now.getTime() / 864e5 + dayShift - 10962.76) / 29.530588) % 1 + 1) % 1
    readonly property string moonName: { const p = phase; return p < 0.03 || p > 0.97 ? Tr.t("новий") : p < 0.22 ? Tr.t("молодий") : p < 0.28 ? Tr.t("перша чверть") : p < 0.47 ? Tr.t("росте") : p < 0.53 ? Tr.t("повний") : p < 0.72 ? Tr.t("спадає") : p < 0.78 ? Tr.t("остання чверть") : Tr.t("старий") }
    readonly property int moonPct: Math.round((1 - Math.cos(2 * Math.PI * phase)) * 50)
    readonly property var sun: {
        const d = now, n = Math.floor((d - new Date(d.getFullYear(), 0, 0)) / 864e5), dec = -0.4093 * Math.cos(2 * Math.PI / 365 * (n + 10)), B = 2 * Math.PI * (n - 81) / 364
        const eq = 9.87 * Math.sin(2 * B) - 7.53 * Math.cos(B) - 1.5 * Math.sin(B), noon = 12 - 30.5 / 15 - d.getTimezoneOffset() / 60 - eq / 60
        const half = Math.acos(Math.max(-1, Math.min(1, -Math.tan(0.8727) * Math.tan(dec)))) * 12 / Math.PI, h = d.getHours() + d.getMinutes() / 60
        const alt = Math.cos((h - noon) / 12 * Math.PI) * Math.cos(dec) * 0.643 + Math.sin(dec) * 0.766, up = h > noon - half && h < noon + half
        const f = v => { v = (v + 24) % 24; return Math.floor(v) + ":" + String(Math.floor(v % 1 * 60)).padStart(2, "0") }
        return { alt: alt, az: up ? (h - noon + half) / (2 * half) : ((h - noon - half + 24) % 24) / (24 - 2 * half), up: up, note: up ? Tr.t("захід о ") + f(noon + half) : Tr.t("схід о ") + f(noon - half) }
    }

    // ── фізика: нахил на пружині, сніг, який збурили, розкручування ──
    property real tilt: 0; property real vt: 0
    property real swirl: 0                      // 0…1 — наскільки збурено
    property real spin: 0; property real vs: 0
    property real sx: 0; property real sy: 0    // куди знесло пластівці
    property real grab: 0
    function shake(e) { vt += (Math.random() < 0.5 ? -1 : 1) * 160 * e; swirl = Math.min(1, swirl + e); vs += 2 * e; shaken(e) }
    property var bands: new Array(16).fill(0)
    readonly property real beat: (bands[0] + bands[1] + bands[2]) / 3
    FrameAnimation {
        property real acc: 0
        running: g.live && win.visible
        onTriggered: {
            acc += Math.min(0.05, frameTime)
            const busy = g.hover || mix.running || actA.running || Math.abs(g.vt) > 1 || g.swirl > 0.2 || Stat.wave.length > 0
            if (!Stat.ac && !busy && acc < 0.031) return                     // від батареї, коли ніхто не чіпає, — 30 кадрів
            const dt = acc; acc = 0
            if (g.end > 0) g.left = Math.max(0, g.end - Date.now())
            const goal = ma.dragging ? g.grab : 0
            g.vt += ((goal - g.tilt) * 210 - g.vt * 8.5) * dt; g.tilt += g.vt * dt
            g.swirl *= Math.exp(-dt / 5.5); g.vs *= Math.exp(-dt / 1.6); g.spin += (0.02 + g.vs) * dt
            g.sx += g.vt * 0.004 * dt; g.sy += (0.055 + 0.10 * g.swirl) * dt
            const w = Stat.wave, a = g.bands; let ch = false
            for (let i = 0; i < 16; i++) { const v = Math.min(1, (w[Math.min(i, w.length - 1)] || 0) / 100), d = v - a[i]; if (Math.abs(d) > 0.002) { a[i] += d * Math.min(1, dt * (d > 0 ? 22 : 7)); ch = true } }
            if (ch) g.bands = a.slice()
            fx.t += dt; g.step(dt)
        }
    }
    Connections { target: Sh; function onFx(ev) { if (win.live) g.event(ev) } }

    Toy {
        id: win
        key: "toy-" + g.key; w: g.w; h: g.h + g.foot; defDx: g.defDx; defDy: g.defDy
        ShaderEffect {
            id: fx
            width: g.w; height: g.h
            property vector2d sz: Qt.vector2d(width, height)
            property vector2d mouse: Qt.vector2d(mx, my)
            property real mx: ma.containsMouse ? ma.mouseX + ma.x : g.w / 2
            property real my: ma.containsMouse ? ma.mouseY + ma.y : g.h / 2
            Behavior on mx { SpringAnimation { spring: 5; damping: 0.6; epsilon: 0.1 } }
            Behavior on my { SpringAnimation { spring: 5; damping: 0.6; epsilon: 0.1 } }
            property real t: 0
            property real mode: g.idx
            property real prev: g.was
            property real k: 1
            property real hov: ma.containsMouse ? 1 : 0
            Behavior on hov { NumberAnimation { duration: 320 } }
            property real act: 0
            property real seed: 0.37
            property real bat: Stat.hasBat ? Stat.pct / 100 : 1
            property real chg: Stat.charging ? 1 : 0
            property real hm: g.now.getHours() + g.now.getMinutes() / 60
            property real sec: g.now.getSeconds()
            property real tim: g.tim
            property real ph: g.phase
            property real alt: g.sun.alt
            property real az: g.sun.az
            property real tilt: g.tilt * Math.PI / 180
            property real swirl: g.swirl
            property real spin: g.spin
            property vector2d off: Qt.vector2d(g.sx, g.sy)
            property vector4d b0: Qt.vector4d(g.bands[0], g.bands[1], g.bands[2], g.bands[3])
            property vector4d b1: Qt.vector4d(g.bands[4], g.bands[5], g.bands[6], g.bands[7])
            property vector4d b2: Qt.vector4d(g.bands[8], g.bands[9], g.bands[10], g.bands[11])
            property vector4d b3: Qt.vector4d(g.bands[12], g.bands[13], g.bands[14], g.bands[15])
            property vector4d ex: g.extra
            property vector4d ex2: g.extra2
            property var tex: g.tex
            property color c1: S.accent
            property color c2: S.accent2
            fragmentShader: g.shader
        }
        Item { id: over; width: g.w; height: g.h }
        MouseArea {
            id: ma
            visible: !g.free
            x: g.hot[0]; y: g.hot[1]; width: g.hot[2]; height: g.hot[3]
            hoverEnabled: true; cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
            pressAndHoldInterval: 380
            property bool dragging: false
            property bool held: false
            property real x0: 0; property real y0: 0; property real lx: 0; property double lt: 0
            property real acc: 0
            onPressed: m => { x0 = lx = m.x; y0 = m.y; lt = Date.now(); dragging = false; held = false }
            onPositionChanged: m => {
                if (!pressed || held) return
                if (!dragging && Math.hypot(m.x - x0, m.y - y0) > 9) dragging = true
                if (!dragging) return
                const now = Date.now(), v = (m.x - lx) / Math.max(8, now - lt); lx = m.x; lt = now            // px/мс
                g.grab = Math.max(-17, Math.min(17, (m.x - x0) * 0.16)); g.vs = Math.max(-9, Math.min(9, g.vs + v * 0.5)); g.swirl = Math.min(1, g.swirl + Math.abs(v) * 0.05)
            }
            onReleased: { if (dragging) { g.shaken(g.swirl); dragging = false; held = true } }
            onCanceled: dragging = false
            onClicked: e => { if (held) return; if (g.clickAct || e.button === Qt.RightButton) g.act(); else g.go(1) }
            onPressAndHold: e => { if (dragging || e.button !== Qt.LeftButton) return; held = true; g.act() }
            onWheel: w => { acc += w.angleDelta.y; if (Math.abs(acc) < 110) return; const d = acc > 0 ? 1 : -1; acc = 0
                            if (g.toy === "timer" && g.end === 0) g.mins = Math.max(1, Math.min(120, g.mins + d)); else if (g.wheel.includes(g.toy)) g.wheeled(g.toy, d); else if (!g.clickAct) g.go(-d) }
        }
        Column {
            visible: g.caption
            anchors.horizontalCenter: parent.horizontalCenter; y: g.h + 2; spacing: 2
            component Cap: T { anchors.horizontalCenter: parent.horizontalCenter; style: Text.Outline; styleColor: "#80000008"; Behavior on opacity { NumberAnimation { duration: 240 } } }
            Cap { text: g.note !== "" ? g.note : g.toys.length ? g.toys[g.idx].n : ""; font.pixelSize: S.px(13); font.weight: Font.DemiBold; opacity: ma.containsMouse || g.note !== "" ? 1 : 0 }
            Cap { text: (g.toys.length ? g.toys[g.idx].h : "") || Tr.t("клік — далі"); color: S.sub; font.pixelSize: S.px(11); opacity: ma.containsMouse ? 1 : 0 }
        }
    }
    property var wheel: []                      // іграшки, у яких коліщатко має свою дію
    property vector4d extra: Qt.vector4d(0, 0, 0, 0)
    property vector4d extra2: Qt.vector4d(0, 0, 0, 0)
    signal step(real dt)                        // щокадру (ігри)
}
