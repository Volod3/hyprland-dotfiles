import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Живий сніг на горизонтальному краї: поволі накопичується до ліміту, осипається, згрібається мишкою.
//    Snow { width: card.width; y: card.y - line; radius: 28; max: 20 }     line — де в цьому елементі проходить край картки
//  Коли сніг лежить спокійно — жодних кадрів: таймер росте раз на 2 с, а досягши ліміту зупиняється зовсім.
// ═══════════════════════════════════════════════════════════════════
Item {
    id: sn
    property bool active: true         // зима
    property bool live: true           // видно на екрані — росте
    property real max: 20              // ліміт товщини, px
    property real minutes: 6           // за скільки набирається майже весь
    property real radius: 18
    property bool drift: false         // замет унизу екрана (без звисання і кутів)
    property bool scoop: true          // мишка згрібає
    property int seed: 1
    property real start: 0             // скільки вже лежить при появі, 0…1 від ліміту
    property var cuts: []              // [[x0, x1], …] — ділянки, закриті іншим вікном
    property color shade: "#b9cdec"
    readonly property real room: 34    // місце над снігом для грудок, що летять
    readonly property real line: max * 1.4 + room
    property real lineY: line
    property real lip: Math.min(9, 3 + max * 0.26)      // наскільки сніг звисає на картку
    height: drift ? line : line + lip + 9
    opacity: active ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutQuad } }

    readonly property real cw: Math.max(8, width / 190)
    readonly property int n: Math.max(4, Math.min(192, Math.ceil(width / cw)))
    property var h: []                 // висоти, px
    property var lim: []               // власний ліміт кожного стовпчика: горбики, до кутів — нуль
    property bool full: false
    property var saved: null           // { h, w, t } — стан, з яким сніг повертається (вікно було на іншому столі)
    function state() { return saved || { h: h.slice(), w: width, t: Date.now() } }
    readonly property int segN: 12
    property var segs: new Array(12).fill(0)      // найбільша висота по 12 ділянках — зона для мишки (Region вікна)

    property int _s: 1
    function rnd() { _s = (_s * 16807) % 2147483647; return _s / 2147483647 }
    function clear() { h = new Array(n).fill(0); full = false; push() }
    function rebuild() {
        if (!ready || width < 20) return
        const m = n
        if (saved && Math.abs(saved.w - width) < 2) { h = saved.h.slice(); const age = saved.t; saved = null; Qt.callLater(() => { let s = Math.min(3600, (Date.now() - age) / 1000); for (let i = 0; i < 40 && s > 0; i++, s -= 20) grow(Math.min(20, s)) }) }
        const old = h
        _s = seed * 7919 + 13
        const p1 = rnd() * 6.28, p2 = rnd() * 6.28, p3 = rnd() * 6.28, a = 150 + rnd() * 90, b = 61 + rnd() * 25, L = new Array(m)
        for (let i = 0; i < m; i++) {
            const x = (i + 0.5) * cw, e = Math.min(x, width - x) - radius * 0.30
            const t = drift ? 1 : Math.max(0, Math.min(1, e / (radius * 1.1 + max)))
            const w = 0.68 + 0.18 * Math.sin(x / a + p1) + 0.11 * Math.sin(x / b + p2) + 0.03 * Math.sin(x / 23 + p3)
            L[i] = max * w * Math.sin(t * Math.PI / 2)
        }
        lim = L
        // старий сніг лишається, підігнаний під нову ширину
        const H = new Array(m)
        for (let i = 0; i < m; i++) H[i] = old.length === 1 ? 0 : old.length > 1 ? Math.min(L[i] * 1.2, old[Math.min(old.length - 1, Math.round(i * (old.length - 1) / (m - 1)))]) : L[i] * start * (0.9 + 0.1 * rnd())
        h = H; full = false; push()
    }
    onWidthChanged: Qt.callLater(rebuild)          // після того, як перерахуються cw і n
    onMaxChanged: Qt.callLater(rebuild)
    onCutsChanged: push()
    property bool ready: false
    Component.onCompleted: { ready = true; rebuild() }

    // насипати за dt секунд
    function grow(dt) {
        if (!lim.length) return
        const k = Math.min(0.5, dt / (minutes * 60) * 3), H = h; let left = 0
        for (let i = 0; i < H.length; i++) { const d = lim[i] - H[i]; if (d > 0) { H[i] += d * k * (0.4 + 1.2 * Math.random()); left += d } }
        for (let q = 0; q < 2; q++) {                                         // де-не-де лягає купкою
            const c = Math.floor(Math.random() * H.length), amp = max * 0.05 * Math.min(1, k * 40)
            for (let i = Math.max(0, c - 3); i <= Math.min(H.length - 1, c + 3); i++) if (H[i] < lim[i]) H[i] += amp * Math.exp(-(i - c) * (i - c) / 3)
        }
        full = left < lim.length * max * 0.02
        settle(H); push()
    }
    // щойно відкрита панель: снігу одразу багато, навіть якщо минулого разу його згребли
    function refill(k) { if (!lim.length) { start = k; return } const H = h; for (let i = 0; i < H.length; i++) H[i] = Math.max(H[i], lim[i] * k * (0.92 + 0.08 * Math.random())); full = false; push() }
    function fill(k) { h = lim.map(v => v * k); full = false; push() }
    function shake() { const H = h; for (let i = 0; i < H.length; i++) H[i] *= 0.55; full = false; push() }        // вікно посунули — частина снігу злетіла
    // крутий схил осипається; повертає, чи ще щось рухалось
    function settle(H) {
        let mv = false; const mx = cw * 0.85
        for (let i = 0; i < H.length - 1; i++) {
            const d = H[i] - H[i + 1]
            if (Math.abs(d) > mx + 0.05) { const q = (Math.abs(d) - mx) * 0.22 * Math.sign(d); H[i] -= q; H[i + 1] += q; mv = true }
        }
        return mv
    }
    Timer { interval: 2000; repeat: true; running: sn.active && sn.live && !sn.full && !loop.running; onTriggered: sn.grow(2) }

    // ── мишка ──
    property real lx: -1
    property real ly: -1
    function touch(x, y) {
        const x0 = lx, y0 = ly, vx = lx < 0 ? 0 : x - lx, vy = lx < 0 ? 0 : y - ly; lx = x; ly = y
        if (!scoop || !h.length || (vx === 0 && vy === 0)) return
        const R = 24, H = h; let got = 0
        const xa = Math.min(x, x0), xb = Math.max(x, x0)                      // швидкий рух — рівна борозна, а не гребінець
        const c0 = Math.max(0, Math.floor((xa - R) / cw)), c1 = Math.min(H.length - 1, Math.floor((xb + R) / cw))
        for (let i = c0; i <= c1; i++) {
            const cx = (i + 0.5) * cw, dx = cx < xa ? cx - xa : cx > xb ? cx - xb : 0; if (Math.abs(dx) > R || H[i] < 0.3) continue
            const yy = Math.abs(vx) < 1 ? y : y0 + (y - y0) * Math.max(0, Math.min(1, (cx - x0) / vx))
            const cut = lineY - (yy + Math.sqrt(R * R - dx * dx) * 0.62)       // нижче цього рівня сніг лишається
            const nh = Math.max(0, Math.min(H[i], cut))
            got += H[i] - nh; H[i] = nh
        }
        if (got < 0.4) return
        full = false
        // третина насувається валиком попереду, решта розлітається
        const dir = vx >= 0 ? 1 : -1, pc = Math.floor((x + dir * R * 1.25) / cw)
        if (Math.abs(vx) > 1) for (let i = pc - 2; i <= pc + 2; i++) if (i >= 0 && i < H.length && lim[i] > 1) H[i] = Math.min(max * 1.35, H[i] + got * 0.33 * [0.1, 0.22, 0.36, 0.22, 0.1][i - pc + 2])
        const cnt = Math.min(7, 1 + Math.round(got * cw / 70))
        for (let q = 0; q < cnt; q++) {
            const it = bits.itemAt(next); next = (next + 1) % bits.count
            if (!it) continue
            it.px = x + (Math.random() - 0.5) * R; it.py = Math.min(lineY - 2, y + (Math.random() - 0.4) * 10)
            it.vx = Math.max(-260, Math.min(260, vx * 14)) * (0.4 + Math.random() * 0.7) + (Math.random() - 0.5) * 70
            it.vy = -50 - Math.random() * 110 + Math.max(-60, Math.min(0, vy * 6)); it.life = 1; it.s = 2 + Math.random() * 3.6
        }
        push(); loop.start()
    }
    function leave() { lx = -1; ly = -1 }
    property int next: 0
    FrameAnimation {
        id: loop
        running: false
        onTriggered: {
            const dt = Math.min(0.04, frameTime); let alive = 0
            for (let i = 0; i < bits.count; i++) {
                const b = bits.itemAt(i); if (!b || b.life <= 0) continue
                b.vy += 620 * dt; b.vx *= 1 - 1.2 * dt; b.px += b.vx * dt; b.py += b.vy * dt; b.life -= dt * 0.85
                const c = Math.floor(b.px / sn.cw)
                if (b.vy > 0 && c >= 0 && c < sn.h.length && b.py > sn.lineY - sn.h[c] && b.py < sn.lineY + 8) {       // впала назад — додалась до кучугури
                    if (sn.lim[c] > 1) sn.h[c] = Math.min(sn.max * 1.35, sn.h[c] + b.s * b.s * 0.55 / sn.cw * 2)
                    b.life = 0
                }
                if (b.life > 0) alive++
            }
            const mv = sn.settle(sn.h); sn.push()
            if (!alive && !mv) stop()
        }
    }
    Repeater {
        id: bits
        model: 36
        Rectangle {
            property real px: 0; property real py: 0; property real vx: 0; property real vy: 0; property real life: 0; property real s: 3
            visible: life > 0
            x: px - width / 2; y: py - height / 2; width: s; height: s; radius: s / 2
            color: "#fbfdff"; opacity: Math.min(1, life * 2.2)
        }
    }

    // ── у шейдер: 12 матриць по 16 висот ──
    function push() {
        const H = h.slice(), m = H.length; if (!m) return
        // край накритої ділянки — пологий схил, а не зріз
        for (const c of cuts) for (let i = 0; i < m; i++) { const x = (i + 0.5) * cw, d = Math.max(c[0] - x, x - c[1]); if (d < 30) { const t = Math.max(0, d / 30); H[i] *= t * (2 - t) } }
        for (let q = 0; q * 16 < m; q++) { const a = H.slice(q * 16, q * 16 + 16); while (a.length < 16) a.push(0); fx["h" + q] = Qt.matrix4x4(a) }
        const g = new Array(segN).fill(0)
        for (let i = 0; i < m; i++) { const s = Math.min(segN - 1, Math.floor((i + 0.5) * segN / m)); if (H[i] > g[s]) g[s] = H[i] }
        for (let s = 0; s < segN; s++) g[s] = g[s] > 1.5 ? Math.ceil(g[s] / 2) * 2 : 0
        if (g.join() !== segs.join()) segs = g
    }
    ShaderEffect {
        id: fx
        width: parent.width; height: parent.height; z: -1
        property vector2d sz: Qt.vector2d(width, height)
        property real line: sn.lineY
        property real r: sn.drift ? 0 : sn.radius
        property real cw: sn.cw
        property real n: sn.n
        property real lip: sn.drift ? 0 : sn.lip
        property real seed: sn.seed % 97
        property color tint: sn.shade
        property matrix4x4 h0; property matrix4x4 h1; property matrix4x4 h2; property matrix4x4 h3; property matrix4x4 h4; property matrix4x4 h5
        property matrix4x4 h6; property matrix4x4 h7; property matrix4x4 h8; property matrix4x4 h9; property matrix4x4 h10; property matrix4x4 h11
        fragmentShader: Qt.resolvedUrl("snow.frag.qsb")
    }
}
