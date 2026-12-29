import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Тема «Зоряні гори» — хребет-струна: на лінії гори можна грати.
//    провести курсором уздовж чи крізь хребет — ноти (вище на горі — вищий звук)     потягнути й відпустити — удар по струні
//    коліщатко — тембр: синт / арфа / дзвін      клік по небу — зірка падає й котиться схилом, граючи      утримати небо — гора грає сама
//    замовк — гора двічі відлунює твою мелодію
//  Звук — tools/strings (живе, лише поки грають). Лінія — shared/ridge.png і shared/string.frag. Коли струна затихла, нічого не малюється.
// ═══════════════════════════════════════════════════════════════════
Scope {
    id: st
    // хребет, 161 точка: частка висоти екрана (та сама лінія, що й у shared/ridge.png)
    readonly property var ridge: [0.7139, 0.7121, 0.7113, 0.7149, 0.7176, 0.7150, 0.7139, 0.7126, 0.7107, 0.7075, 0.7074, 0.7057, 0.7056, 0.7045, 0.7010, 0.6982, 0.6965, 0.6917, 0.6888, 0.6862, 0.6826, 0.6801, 0.6790, 0.6813, 0.6759, 0.6748, 0.6712, 0.6609, 0.6493, 0.6343, 0.6347, 0.6279, 0.6227, 0.6195, 0.6167, 0.6176, 0.6194, 0.6194, 0.6159, 0.6131, 0.6111, 0.6100, 0.6067, 0.6046, 0.6012, 0.5962, 0.5911, 0.5894, 0.5907, 0.5907, 0.5907, 0.5923, 0.5973, 0.6000, 0.5990, 0.5962, 0.5920, 0.5865, 0.5831, 0.5787, 0.5748, 0.5702, 0.5659, 0.5624, 0.5592, 0.5559, 0.5500, 0.5452, 0.5415, 0.5356, 0.5292, 0.5166, 0.5016, 0.4910, 0.4811, 0.4714, 0.4561, 0.4438, 0.4406, 0.4461, 0.4386, 0.4398, 0.4434, 0.4436, 0.4463, 0.4657, 0.4793, 0.4736, 0.4799, 0.4791, 0.4809, 0.4769, 0.4824, 0.4909, 0.5046, 0.5136, 0.5230, 0.5267, 0.5334, 0.5397, 0.5428, 0.5539, 0.5611, 0.5654, 0.5696, 0.5729, 0.5761, 0.5789, 0.5810, 0.5839, 0.5885, 0.5917, 0.5889, 0.5880, 0.5972, 0.5999, 0.6039, 0.6055, 0.6059, 0.6128, 0.6295, 0.6434, 0.6478, 0.6417, 0.6451, 0.6400, 0.6449, 0.6517, 0.6569, 0.6630, 0.6615, 0.6662, 0.6718, 0.6795, 0.6856, 0.6930, 0.7002, 0.7063, 0.7146, 0.7212, 0.7268, 0.7338, 0.7352, 0.7477, 0.7526, 0.7528, 0.7528, 0.7567, 0.7593, 0.7633, 0.7673, 0.7707, 0.7723, 0.7740, 0.7750, 0.7759, 0.7759, 0.7737, 0.7692, 0.7792, 0.7869]
    function top(u) { const q = Math.max(0, Math.min(159.999, u * 160)), i = Math.floor(q); return ridge[i] + (ridge[i + 1] - ridge[i]) * (q - i) }
    readonly property int cells: 26
    function noteOf(u) { const c = Math.max(0, Math.min(cells - 1, Math.floor(u * cells))); return Math.max(0, Math.min(17, Math.round((0.785 - top((c + 0.5) / cells)) / 0.345 * 15) + (c % 2 ? 2 : 0))) }
    property int timbre: 0
    readonly property var names: ["синт", "арфа", "дзвін"]
    readonly property var tones: ["#b48cff", "#7fd8ff", "#ffd9a0"]

    IpcHandler { target: "mountain"; function star(): void { win.star(win.width * (0.3 + 0.4 * Math.random()), 4) } function play(): void { win.auto = !win.auto } function pluck(u: real, v: real): void { win.pluck(u, v, true) } function timbre(i: int): void { st.timbre = i % 3 } }
    Connections { target: Sh; function onFx(ev) { if (win.live && (ev === "notify" || ev === "unlock" || ev === "theme")) win.star(win.width * (0.3 + 0.4 * Math.random()), 4) } }

    // ── голос ──
    Process { command: ["sh", "-c", "[ -f \"$HOME/.cache/nshell-strings.npy\" ] || exec nice -n 15 \"$0\" --build", S.tools + "/strings"]; running: true }
    Process { id: voice; command: [S.tools + "/strings"]; stdinEnabled: true }
    Timer { id: voiceT; interval: 25000; onTriggered: if (win.auto || win.hot) restart(); else voice.running = false }
    function wake() { if (!voice.running) voice.running = true; voiceT.restart() }
    function sound(n, v, u) { wake(); voice.write(n + " " + v.toFixed(2) + " " + ((u * 2 - 1) * 0.75).toFixed(2) + " " + timbre + "\n") }

    PanelWindow {
        id: win
        screen: Sh.screens[0]; color: "transparent"; exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom; WlrLayershell.namespace: "nshell-toy"
        readonly property real scrH: screen ? screen.height : 1080
        readonly property real y0: 0.24                       // вікно — лише смуга неба з хребтом, не весь екран
        anchors { top: true; left: true; right: true }
        margins.top: Math.round(scrH * y0); implicitHeight: Math.round(scrH * 0.61)
        readonly property var mon: Hyprland.monitors.values.find(m => screen && m.name === screen.name) || null
        readonly property bool covered: !!mon && !!mon.activeWorkspace && mon.activeWorkspace.toplevels.values.length > 0
        readonly property bool live: !covered && Stat.profile !== "power-saver"
        readonly property real k: Math.max(0.6, scrH / 1080)
        readonly property bool hot: ma.containsMouse
        function ry(x) { return (st.top(x / width) - margins.top / scrH) * scrH }
        onCoveredChanged: if (covered) { auto = false; ball.on = false; phrase = []; echoT.stop(); replay.stop() }

        // мишу ловить лише небо й сама лінія: усе, що нижче, лишається шпалерам і плеєру
        property var cols: { const o = []; for (let i = 0; i < 20; i++) { let m = 0; for (let j = 0; j <= 8; j++) m = Math.max(m, st.top((i + j / 8) / 20)); o.push(m) } return o }
        component Col: Region { property int i: 0; x: Math.floor(win.width * i / 20); width: win.covered ? 0 : Math.ceil(win.width / 20) + 1; height: win.covered ? 0 : Math.round((win.cols[i] - win.y0) * win.scrH + 30 * win.k) }
        mask: Region { width: 0; height: 0
            Col { i: 0 } Col { i: 1 } Col { i: 2 } Col { i: 3 } Col { i: 4 } Col { i: 5 } Col { i: 6 } Col { i: 7 } Col { i: 8 } Col { i: 9 }
            Col { i: 10 } Col { i: 11 } Col { i: 12 } Col { i: 13 } Col { i: 14 } Col { i: 15 } Col { i: 16 } Col { i: 17 } Col { i: 18 } Col { i: 19 } }

        // ── фізика: хвильове рівняння на 192 точках, крок 1/240 с ──
        readonly property int nn: 192
        property var d: new Float32Array(192)
        property var v: new Float32Array(192)
        property bool busy: false
        property real acc: 0
        function push() {
            const f = i => { const o = i * 16; return Qt.matrix4x4(d[o], d[o + 1], d[o + 2], d[o + 3], d[o + 4], d[o + 5], d[o + 6], d[o + 7], d[o + 8], d[o + 9], d[o + 10], d[o + 11], d[o + 12], d[o + 13], d[o + 14], d[o + 15]) }
            line.h0 = f(0); line.h1 = f(1); line.h2 = f(2); line.h3 = f(3); line.h4 = f(4); line.h5 = f(5); line.h6 = f(6); line.h7 = f(7); line.h8 = f(8); line.h9 = f(9); line.h10 = f(10); line.h11 = f(11)
        }
        function wave(dt) {
            acc = Math.min(acc + dt, 0.034)
            const h = 1 / 240, c2 = 205 * 205, n = nn
            while (acc >= h) {
                acc -= h
                for (let i = 1; i < n - 1; i++) v[i] += (c2 * (d[i - 1] - 2 * d[i] + d[i + 1])) * h
                let p = v[0]
                for (let i = 1; i < n - 1; i++) { const q = v[i]; v[i] = (q + 0.018 * (p - 2 * q + v[i + 1])) * 0.9925; p = q }
                for (let i = 1; i < n - 1; i++) d[i] += v[i] * h
                if (pull.on) shape()
            }
            let m = 0; for (let i = 0; i < n; i += 2) m = Math.max(m, Math.abs(d[i]) + Math.abs(v[i]) * 0.004)
            return m
        }
        function bump(u, a) { const c = u * nn; for (let i = Math.max(1, Math.floor(c - 14)); i < Math.min(nn - 1, c + 14); i++) d[i] += a * Math.exp(-(i - c) * (i - c) / 22); busy = true }
        QtObject { id: pull; property bool on: false; property real u: 0; property real a: 0 }
        function shape() { const c = pull.u * nn; for (let i = 1; i < nn - 1; i++) { const w = Math.max(0, 1 - Math.abs(i - c) / 30); if (w > 0) { d[i] = pull.a * w * (1.35 - 0.35 * w); v[i] = 0 } } }

        // ── удар по струні: звук, хвиля, іскра в небо ──
        property var phrase: []
        property real lastAt: 0
        property var cellAt: ({})
        function pluck(u, s, mine) {
            if (!live || u <= 0.004 || u >= 0.996) return
            const now = Date.now(), c = Math.floor(u * st.cells)
            if (now - (cellAt[c] || 0) < 70) return
            cellAt[c] = now
            st.sound(st.noteOf(u), 0.25 + 0.75 * s, u); bump(u, -(14 + 30 * s) * k); spark(u, s)
            if (mine) { if (!phrase.length || now - lastAt > 1700) phrase = []; if (phrase.length < 48) phrase.push([now, u, s]); lastAt = now; replay.stop(); echoT.restart() }
        }
        // ── відлуння: замовк — гора повторює мелодію двічі, щоразу тихіше ──
        Timer { id: echoT; interval: 1650; onTriggered: if (!win.auto && !ball.on && !pull.on && win.phrase.length > 2) { replay.q = win.phrase.slice(); replay.i = 0; replay.pass = 1; replay.t0 = Date.now(); replay.go() } }
        Timer {
            id: replay
            property var q: []; property int i: 0; property int pass: 1; property real t0: 0
            function go() { const w = q[i][0] - q[0][0] - (Date.now() - t0); interval = Math.max(1, w); restart() }
            onTriggered: { win.pluck(q[i][1], q[i][2] * (pass === 1 ? 0.42 : 0.16), false); if (++i < q.length) go(); else if (pass === 1) { pass = 2; i = 0; t0 = Date.now() + 900; go() } }
        }
        // ── гора грає сама: блукає схилом, часом бере другий голос ──
        property bool auto: false
        onAutoChanged: { if (auto) { echoT.stop(); replay.stop(); autoT.pos = 0.45; autoT.n = 0; autoT.interval = 60; autoT.start(); say("гора грає сама · утримай ще раз — стихне") } else autoT.stop() }
        Timer {
            id: autoT; repeat: true
            property real pos: 0.45; property int n: 0; property int dir: 1
            onTriggered: {
                if (Math.random() < 0.22) dir = -dir
                pos += dir * (Math.random() < 0.7 ? 1 : 2) / st.cells; if (pos < 0.10) { pos = 0.14; dir = 1 } if (pos > 0.88) { pos = 0.84; dir = -1 }
                const strong = n % 8 === 0; win.pluck(pos, strong ? 0.5 : 0.12 + 0.2 * Math.random(), false); if (strong) win.pluck(Math.random() < 0.5 ? 0.05 + 0.1 * Math.random() : 0.88 + 0.08 * Math.random(), 0.45, false)
                n++; const r = Math.random(); interval = n % 16 === 15 ? 1960 : r < 0.62 ? 280 : r < 0.9 ? 560 : 840
            }
        }

        // ── зірка, що котиться схилом ──
        QtObject { id: ball; property bool on: false; property real x: 0; property real y: 0; property real vx: 0; property real vy: 0; property int dir: 1; property int hits: 0; property real life: 0 }
        function star(x, y) { if (!live) return; st.wake(); ball.x = Math.max(20, Math.min(width - 20, x)); ball.y = Math.min(y, ry(x) - 30 * k); const h = 0.02; ball.dir = st.top(ball.x / width + h) > st.top(ball.x / width - h) ? 1 : -1; ball.vx = ball.dir * 70 * k; ball.vy = 0; ball.hits = 0; ball.life = 0; ball.on = true; busy = true }
        function roll(dt) {
            const b = ball; b.life += dt; b.vy += 1150 * k * dt; b.x += b.vx * dt; b.y += b.vy * dt
            const g = ry(b.x) - 5 * k
            if (b.y > g && b.vy > -200) {
                const e = 26 * k, s = (ry(b.x + e) - ry(b.x - e)) / (2 * e), l = Math.hypot(1, s), nx = s / l, ny = -1 / l, vn = b.vx * nx + b.vy * ny
                b.y = g
                if (vn < 0) {                               // відскок; униз схилом швидше, але завжди в один бік — інакше зірка застрягає в сідловині
                    b.vx = b.dir * Math.max(120 * k, Math.min(230 * k, (b.vx - 1.5 * vn * nx) * b.dir + 30 * k)); b.vy = Math.max(-420 * k, Math.min(-(170 + 90 * Math.random()) * k, b.vy - 1.5 * vn * ny))
                    b.hits++; pluck(b.x / width, Math.max(0.18, Math.min(0.8, -vn / (900 * k))), false)
                }
            }
            if (b.x < -20 || b.x > width + 20 || b.hits > 18 || b.life > 14) b.on = false
        }
        FrameAnimation {
            running: win.live && (win.busy || ball.on || pull.on)
            onTriggered: { const dt = Math.min(0.034, frameTime); if (ball.on) win.roll(dt); const m = win.wave(dt); if (m < 0.3 && !ball.on && !pull.on) { win.d.fill(0); win.v.fill(0); win.busy = false } win.push() }
        }

        // ── малюнок ──
        Image { id: rid; source: Qt.resolvedUrl("ridge.png"); visible: false; smooth: false; cache: false }
        ShaderEffect {
            id: line
            anchors.fill: parent; visible: win.live && rid.status === Image.Ready && (win.busy || hov > 0 || pull.on)
            property var tex: rid
            property vector2d sz: Qt.vector2d(width, height); property real topy: win.margins.top / win.scrH; property real scrH: win.scrH; property real px: win.k
            property real hx: ma.mouseX; Behavior on hx { SmoothedAnimation { velocity: -1; duration: 90 } }
            property real hov: win.hot && ma.near && !win.covered ? 1 : 0; Behavior on hov { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
            property color tone: st.tones[st.timbre]; Behavior on tone { ColorAnimation { duration: 400 } }
            // шпалери ледь рухаються за курсором — лінія разом із ними
            property real nx: ma.seen ? ma.mouseX / win.width * 2 - 1 : 0; property real ny: ma.seen ? (ma.mouseY + win.margins.top) / win.scrH * 2 - 1 : 0
            Behavior on nx { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } } Behavior on ny { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            property vector2d sh: Qt.vector2d(-nx * 2.8 * win.k, -ny * 2.8 * win.k)
            property matrix4x4 h0; property matrix4x4 h1; property matrix4x4 h2; property matrix4x4 h3; property matrix4x4 h4; property matrix4x4 h5
            property matrix4x4 h6; property matrix4x4 h7; property matrix4x4 h8; property matrix4x4 h9; property matrix4x4 h10; property matrix4x4 h11
            Component.onCompleted: win.push()
            fragmentShader: Qt.resolvedUrl("string.frag.qsb")
        }
        // іскри: кожна нота піднімається й кілька секунд світить зіркою
        property int sparkI: 0
        function spark(u, s) { const p = sparks.itemAt(sparkI = (sparkI + 1) % sparks.count); if (p) p.fire(u * width, ry(u * width), s) }
        Repeater {
            id: sparks; model: 28
            Item {
                id: sp
                property real go: 0; property real x0: 0; property real y1: 0; property real up: 0; property real sway: 0; property real big: 1; property color tone: "#fff"
                function fire(x, y, s) { x0 = x; y1 = y; big = 0.85 + 0.8 * s; up = (70 + 190 * Math.random()) * win.k; sway = (Math.random() - 0.5) * 50 * win.k; tone = st.tones[st.timbre]; an.restart() }
                visible: an.running
                x: x0 + sway * go; y: Math.max(6, y1 - up * (1 - Math.pow(1 - go, 3)))
                opacity: go < 0.06 ? go / 0.06 : go > 0.55 ? (1 - go) / 0.45 : 1
                Image { source: Qt.resolvedUrl("puff.png"); anchors.centerIn: parent; width: 30 * win.k * sp.big; height: width; opacity: 0.30 }
                Rectangle { anchors.centerIn: parent; width: 9 * win.k * sp.big; height: width; radius: width / 2; color: sp.tone; opacity: 0.5 }
                Rectangle { anchors.centerIn: parent; width: 4 * win.k * sp.big; height: width; radius: width / 2; color: "#ffffff" }
                NumberAnimation { id: an; target: sp; property: "go"; from: 0; to: 1; duration: 2600 }
            }
        }
        Item {
            visible: ball.on; x: ball.x; y: ball.y
            Rectangle { readonly property real l: Math.min(120, Math.hypot(ball.vx, ball.vy) * 0.11) * win.k; width: l; height: 3 * win.k; radius: height / 2; x: -l; y: -height / 2; transformOrigin: Item.Right; rotation: Math.atan2(ball.vy, ball.vx) * 180 / Math.PI
                        gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#00cfe4ff" } GradientStop { position: 1; color: "#d0ffffff" } } }
            Image { source: Qt.resolvedUrl("puff.png"); anchors.centerIn: parent; width: 44 * win.k; height: width; opacity: 0.6 }
            Rectangle { anchors.centerIn: parent; width: 8 * win.k; height: width; radius: width / 2; color: "#ffffff" }
        }

        // ── підказка ──
        property string msg: ""
        property int hinted: 0
        function say(t) { msg = t; msgT.restart() }
        Timer { id: msgT; interval: 2600; onTriggered: win.msg = "" }
        Rectangle {
            width: tt.implicitWidth + 24; height: tt.implicitHeight + 12; radius: height / 2; color: "#b00a1430"; border.width: 1; border.color: "#30c8dcff"
            x: Math.round(Math.max(12, Math.min(win.width - width - 12, win.width * 0.4995 - width / 2))); y: Math.round(win.ry(win.width * 0.4995) - 26 * win.k - height)
            opacity: win.msg && win.live ? 1 : 0; visible: opacity > 0; Behavior on opacity { NumberAnimation { duration: 260 } }
            T { id: tt; property string keep: ""; readonly property string now: win.msg; onNowChanged: if (now) keep = now; anchors.centerIn: parent; text: keep; color: "#eef5ff"; font.pixelSize: S.px(12); font.weight: Font.Medium }
        }

        MouseArea {
            id: ma; anchors.fill: parent; hoverEnabled: true; pressAndHoldInterval: 420; preventStealing: true
            property real lx: -1; property real ly: 0; property int cell: -1; property bool seen: false; property real vel: 0; property real lt: 0
            readonly property bool near: Math.abs(mouseY - win.ry(mouseX)) < 46 * win.k
            cursorShape: pull.on ? Qt.ClosedHandCursor : near ? Qt.PointingHandCursor : Qt.ArrowCursor
            onEntered: { seen = true; lx = -1; st.wake() }
            onExited: { lx = -1; cell = -1 }
            onNearChanged: if (near && win.hinted < 2) { win.hinted++; win.say("проведи по хребту — він грає · потягни й відпусти · коліщатко — звук") }
            onPositionChanged: m => {
                const now = Date.now(), r = win.ry(m.x), s = m.y - r
                if (pull.on) { pull.a = Math.max(-100 * win.k, Math.min(100 * win.k, s)); pull.u = Math.max(0.01, Math.min(0.99, m.x / width)); win.busy = true; return }
                if (lx >= 0) {
                    const dx = m.x - lx, dy = m.y - ly, dt = Math.max(4, now - lt), sp = Math.min(1, Math.hypot(dx, dy) / dt / (2.6 * win.k)); vel += (sp - vel) * 0.5
                    const steps = Math.min(40, Math.max(1, Math.ceil(Math.abs(dx) / (width / st.cells / 3))))
                    let ps = ly - win.ry(lx)
                    for (let i = 1; i <= steps; i++) {                      // швидкий рух не пропускає жодної ноти
                        const x = lx + dx * i / steps, q = ly + dy * i / steps - win.ry(x), c = Math.floor(x / width * st.cells), close = Math.abs(q) < 16 * win.k
                        if (q * ps < 0 && Math.abs(dy) > Math.abs(dx) * 0.6 || close && c !== cell) { win.pluck(x / width, 0.15 + 0.85 * vel, true); cell = c }
                        if (!close) cell = -1
                        ps = q
                    }
                }
                lx = m.x; ly = m.y; lt = now
            }
            property bool held: false; property bool wasPull: false
            onPressed: m => { held = false; wasPull = false; if (Math.abs(m.y - win.ry(m.x)) < 30 * win.k) { pull.u = m.x / width; pull.a = m.y - win.ry(m.x); pull.on = true; wasPull = true; win.busy = true } }
            onReleased: { if (!pull.on) return; pull.on = false; const s = Math.min(1, Math.abs(pull.a) / (90 * win.k)); lx = -1; cell = Math.floor(pull.u * st.cells); win.cellAt = ({}); if (s > 0.08) { const a = pull.u; win.pluck(a, s, true) } else win.pluck(pull.u, 0.35, true) }
            onCanceled: pull.on = false
            onPressAndHold: if (!wasPull) { held = true; win.auto = !win.auto }
            onClicked: m => { if (!held && !wasPull) win.star(m.x, m.y) }
            property real wh: 0
            onWheel: w => { wh += w.angleDelta.y; if (Math.abs(wh) < 100) return; st.timbre = (st.timbre + (wh > 0 ? 1 : 2)) % 3; wh = 0; win.say("звук: " + st.names[st.timbre]); win.pluck(Math.max(0.01, Math.min(0.99, mouseX / width)), 0.4, false) }
        }
    }
}
