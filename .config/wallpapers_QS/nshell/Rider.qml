import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Shapes

// ═══════════════════════════════════════════════════════════════════
//  Тема «Зоряні гори» — сноубордист: їде нічним схилом унизу екрана.
//    клік — стрибок · тримати в повітрі — сальто назад · збирай зірки, перестрибуй каміння · приземлись рівно
//  Не чіпаєш — катається сам. Музика грає — дальні хребти дихають у такт. Сповіщення — він стрибає сальто.
//  Схил малює shared/rider.frag (та сама формула, що й hill()), самого сноубордиста й шарф — звідси.
// ═══════════════════════════════════════════════════════════════════
Scope {
    id: rd
    readonly property real strip: win.implicitHeight
    property int best: 0
    FileView { id: mem; path: S.home + "/.cache/nshell-rider"; blockLoading: true; printErrors: false }
    Component.onCompleted: best = Number(mem.text()) || 0
    IpcHandler { target: "rider"; function jump(): void { win.press(true) } function trick(): void { win.trick() } }
    Connections { target: Sh; function onFx(ev) { if (win.live && !win.play) win.trick() } }
    PanelWindow {
        id: win
        screen: Sh.screens[0]; color: "transparent"; exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom; WlrLayershell.namespace: "nshell-toy"
        anchors { left: true; right: true; bottom: true }
        readonly property real sh: screen ? screen.height : 1080
        readonly property real k: Math.max(0.62, Math.min(1.6, sh / 1080))
        implicitHeight: Math.round(330 * k)
        readonly property var mon: Hyprland.monitors.values.find(m => screen && m.name === screen.name) || null
        readonly property bool covered: !!mon && !!mon.activeWorkspace && mon.activeWorkspace.toplevels.values.length > 0
        readonly property bool live: !covered && Stat.profile !== "power-saver"
        mask: Region { y: Math.round(110 * win.k); width: win.covered ? 0 : win.width; height: win.covered ? 0 : win.height - y }

        // ── світ ── (усе в пікселях 1080-го екрана; масштаб — у самому кінці)
        readonly property real vw: width / k
        readonly property real sx: Math.round(vw * 0.27)          // де на екрані сноубордист
        function hill(x) { return 214 + 40 * Math.sin(x / 310 + 0.4) + 21 * Math.sin(x / 143 + 1.7) + 6 * Math.sin(x / 67) }
        function slope(x) { return Math.cos(x / 310 + 0.4) * 40 / 310 + Math.cos(x / 143 + 1.7) * 21 / 143 + Math.cos(x / 67) * 6 / 67 }
        property real wx: 1000 + Math.random() * 4000
        property real py: hill(wx)
        property real v: 300; property real vy: 0; property real rot: 0; property real turned: 0; property real tuck: 0
        property real flop: 0; property bool air: false; property bool held: false; property bool play: false; property real down: 0      // down > 0 — лежить у снігу
        property real run: 0; property int stars: 0; property int bonus: 0; property real auto_: 0; property real t: 0
        readonly property int score: Math.floor(run / 14) + stars * 10 + bonus
        property var items: []                                   // { x, y, s: 1 зірка / 0 камінь, on }
        property real edge: 0
        property string shout: ""
        function yell(s) { shout = s; yA.restart() }

        function press(user) {
            if (user) { if (!play) { play = true; run = 0; stars = 0; bonus = 0 } idleT.restart() }
            if (down > 0) { if (down < 0.6) return; down = 0; v = 220; return }
            held = true; if (air) return
            air = true; vy = v * slope(wx) * 0.35 - 455; turned = 0; snow(8, 0.6); if (play) Sh.tool(["sfx", "hop"])
        }
        function trick() { if (!air && down <= 0) { auto_ = 1; press(false); held = true } }
        function fall() {
            down = 1.7; flop = rot - ((rot % 360) + 360) % 360 + 440; air = false; held = false; auto_ = 0; snow(26, 1.5); if (play) { Sh.tool(["sfx", "tumble"]); const s = score; if (s > rd.best) { rd.best = s; mem.setText(String(s)); yell("Рекорд — " + s + "!") } else yell(s + " · рекорд " + rd.best) }
        }
        function spawn() {
            while (edge < wx + vw + 500) {
                edge += 420 + Math.random() * 520; const l = items.filter(o => o.x > wx - sx - 80)
                if (Math.random() < 0.52) l.push({ x: edge, y: 0, s: 0, on: true, z: 0.8 + Math.random() * 0.5 })
                if (Math.random() < 0.75) { const n = 4 + Math.floor(Math.random() * 3), c = l.length && l[l.length - 1].s === 0 ? edge : edge + 180; for (let i = 0; i < n; i++) { const q = (i - (n - 1) / 2) / ((n - 1) / 2); l.push({ x: c + q * 120 + 12, y: 96 - 46 * q * q, s: 1, on: true, z: 1 }) } }
                items = l
            }
        }
        onPlayChanged: if (!play) { held = false }
        Timer { id: idleT; interval: 7000; onTriggered: if (!ma.containsMouse || win.down <= 0 && !win.air) { if (ma.containsMouse) { restart(); return } win.play = false } }

        // ── сніг з-під дошки: 40 сніжинок по колу, без нових об'єктів ──
        property var dust: Array.from({ length: 40 }, () => ({ x: 0, y: 0, vx: 0, vy: 0, a: 0, r: 2 })); property int di: 0
        function snow(n, f) { for (let i = 0; i < n; i++) { const d = dust[di]; di = (di + 1) % 40; d.x = wx - 16 - Math.random() * 10; d.y = py - 1; d.vx = v * (0.15 + 0.35 * Math.random()) * (f > 1 ? 1 : 0.7) - 40 * f; d.vy = -(30 + 120 * Math.random()) * f; d.a = 0.9; d.r = 1.2 + 2.2 * Math.random() } }
        property int tick: 0
        // шарф: ланцюжок, що тягнеться за шиєю
        property var sc: Array.from({ length: 8 }, (_, i) => [-i * 6, 0])
        property var pts: []

        FrameAnimation {
            property real acc: 0
            running: win.live && win.visible
            onTriggered: {
                acc += Math.min(0.05, frameTime); if (acc < (win.play ? (Stat.ac ? 0 : 0.015) : Stat.ac ? 0.015 : 0.031)) return
                const dt = Math.min(0.04, acc); acc = 0; const w = win; w.t += dt; w.spawn()
                const g = w.hill(w.wx), m = w.slope(w.wx)
                if (w.down > 0) { w.v *= Math.exp(-dt * 3.2); w.down -= dt; w.rot += (w.flop - w.rot) * Math.min(1, dt * 3.6); w.wx += w.v * dt; w.py = w.hill(w.wx); if (w.v > 40 && Math.random() < 0.5) w.snow(1, 0.8)
                    if (w.down <= 0) { w.down = 0; w.v = 200; w.run = 0; w.stars = 0; w.bonus = 0; w.items = w.items.filter(o => o.s || o.x < w.wx - 60 || o.x > w.wx + 500) } }
                else {
                    const goal = w.play ? Math.min(560, 340 + w.run / 90) : 265; w.v += ((goal - w.v) * 0.9 + m * 330) * dt; w.wx += w.v * dt; w.run += w.v * dt
                    if (w.air) {
                        w.vy += (w.held && w.vy < 0 ? 780 : 1080) * dt; w.py += w.vy * dt
                        const spin = w.held && (w.vy > -330 || w.auto_ > 0); w.tuck += ((spin ? 1 : 0) - w.tuck) * Math.min(1, dt * 12); if (spin) { const r = (w.auto_ > 0 ? 415 : 430) * dt; w.rot -= r; w.turned += r; if (w.auto_ > 0 && w.turned > 352) { w.held = false; w.auto_ = 0 } } else { const a = Math.atan(w.slope(w.wx + 60)) * 57.3, e = ((a - w.rot + 540) % 360 + 360) % 360 - 180; w.rot += e * Math.min(1, dt * (Math.abs(e) < 75 ? 4.5 : 0.6)) }
                        const g2 = w.hill(w.wx); if (w.py >= g2 && w.vy > 0) {
                            const a = Math.atan(w.slope(w.wx)) * 57.3, e = ((a - w.rot + 540) % 360 + 360) % 360 - 180; w.py = g2; w.air = false; const n = Math.round(w.turned / 360)
                            if (Math.abs(e) > 62 && w.play) w.fall(); else { w.rot = a - e; w.snow(12, 0.9); if (n > 0) { w.bonus += 50 * n; if (w.play) { w.yell(n > 1 ? "Подвійне сальто! +" + 50 * n : "Сальто! +50"); Sh.tool(["sfx", "star"]) } w.v += 60 } }
                            w.turned = 0; w.auto_ = 0 }
                    } else { w.py = w.hill(w.wx); const a = Math.atan(w.slope(w.wx)) * 57.3; w.rot += (((a - w.rot + 540) % 360 + 360) % 360 - 180) * Math.min(1, dt * 16); w.tuck += (0.25 - w.tuck) * Math.min(1, dt * 9); if (Math.random() < dt * 34) w.snow(1, 0.42) }
                    // зірки, каміння, автопілот
                    let ch = false; for (const o of w.items) { if (!o.on) continue; const dx = o.x - w.wx; if (dx > 150 || dx < -40) continue
                        if (o.s) { if (Math.hypot(dx, w.hill(o.x) - o.y - (w.py - 24)) < 34) { o.on = false; ch = true; if (w.play) { w.stars++; Sh.tool(["sfx", "star"]) } } }
                        else if (Math.abs(dx) < 17 && w.hill(o.x) - w.py < 20 * o.z) { if (w.play) { w.fall(); break } }
                        else if (!w.play && !w.air && dx > 0 && dx < 92) { if (Math.random() < 0.45) w.trick(); else { w.press(false); w.held = false } } }
                    if (ch) w.items = w.items.slice()
                }
                for (const d of w.dust) if (d.a > 0) { d.vy += 420 * dt; d.x += d.vx * dt; d.y += d.vy * dt; d.a -= dt * 1.5 }
                // шарф
                const r = w.rot * Math.PI / 180, cr = Math.cos(r), sr = Math.sin(r), nx = 1 * cr + 36 * sr, ny = 1 * sr - 36 * cr, c = w.sc; c[0] = [nx, ny]
                for (let i = 1; i < 8; i++) { const wv = Math.sin(w.t * 13 - i * 0.9) * (1.2 + i * 0.7), tx = c[i - 1][0] - 5.6, ty = c[i - 1][1] + wv * 0.5 + (w.air ? w.vy * 0.006 : 0.8) - 0; let ax = c[i][0] + (tx - c[i][0]) * Math.min(1, dt * 26), ay = c[i][1] + (ty - c[i][1]) * Math.min(1, dt * 20); const dx = ax - c[i - 1][0], dy = ay - c[i - 1][1], l = Math.hypot(dx, dy) || 1; c[i] = [c[i - 1][0] + dx / l * 5.6, c[i - 1][1] + dy / l * 5.6] }
                w.pts = c.map(q => Qt.point(q[0], q[1])); w.tick++
            }
        }
        property var wave: Stat.wave
        component B4: Behavior { NumberAnimation { duration: 120 } }
        Item {
            id: world
            width: win.vw; height: 330; scale: win.k; transformOrigin: Item.TopLeft
            opacity: 0; Component.onCompleted: opacity = 1; Behavior on opacity { NumberAnimation { duration: 900 } }
            ShaderEffect {
                anchors.fill: parent
                property vector2d sz: Qt.vector2d(width, height); property real x0: win.wx - win.sx; property real t: win.t; property real rx: win.sx; property real ry: win.py; property real gr: win.air ? 0.6 : 1; property real lift: Math.max(0, win.hill(win.wx) - win.py)
                function b(i) { const w = win.wave; return w.length ? Math.min(1, (w[i] || 0) / 100) : 0 }
                property vector4d b0: Qt.vector4d(b(0), b(1), b(3), b(5)); property vector4d b1: Qt.vector4d(b(7), b(9), b(11), b(13)); property color c1: S.accent
                Behavior on b0 { PropertyAnimation { duration: 110 } } Behavior on b1 { PropertyAnimation { duration: 110 } }
                fragmentShader: Qt.resolvedUrl("rider.frag.qsb")
            }
            // каміння й зірки
            Repeater {
                model: 24
                Item {
                    id: it
                    required property int index
                    readonly property var o: win.items[index] || null
                    visible: !!o && (o.on || gone > 0) && x > -60 && x < world.width + 60
                    x: o ? o.x - win.wx + win.sx : -99; y: o ? win.hill(o.x) - o.y : 0
                    readonly property bool star: !!o && o.s === 1
                    readonly property bool on: !!o && o.on
                    property real gone: 0
                    onOnChanged: if (!on && o && star) pick.restart()
                    NumberAnimation { id: pick; target: it; property: "gone"; from: 1; to: 0; duration: 380; easing.type: Easing.OutQuad }
                    Image { visible: it.star; source: Qt.resolvedUrl("puff.png"); anchors.centerIn: starS; width: 40; height: 40; opacity: it.on ? 0.30 : 0.6 * it.gone; scale: it.on ? 1 : 2 - it.gone }
                    Shape { id: starS; visible: it.star; x: -9; y: -9 - 1.5 * Math.sin(win.t * 3 + it.index); width: 18; height: 18; preferredRendererType: Shape.CurveRenderer; opacity: it.on ? 1 : it.gone; scale: it.on ? 0.92 + 0.08 * Math.sin(win.t * 4 + it.index) : 1.9 - it.gone * 0.9
                        ShapePath { strokeWidth: -1; fillColor: "#ffe7a3"; PathPolyline { path: Array.from({ length: 9 }, (_, i) => { const a = i * Math.PI / 4, r = i % 2 ? 3 : 9; return Qt.point(9 + r * Math.sin(a), 9 - r * Math.cos(a)) }) } } }
                    Shape { visible: !!it.o && it.o.s === 0; x: -20; y: -21; width: 40; height: 28; preferredRendererType: Shape.CurveRenderer; scale: it.o ? it.o.z : 1; transformOrigin: Item.Bottom; rotation: it.o ? Math.atan(win.slope(it.o.x)) * 57.3 : 0
                        ShapePath { strokeWidth: -1; fillGradient: LinearGradient { x1: 8; y1: 0; x2: 30; y2: 28; GradientStop { position: 0; color: "#5d6f93" } GradientStop { position: 1; color: "#141d33" } } PathPolyline { path: [Qt.point(3, 27), Qt.point(6, 15), Qt.point(13, 6), Qt.point(22, 3), Qt.point(31, 10), Qt.point(37, 21), Qt.point(38, 27)] } }
                        ShapePath { strokeWidth: -1; fillColor: "#e6f0ff"; PathPolyline { path: [Qt.point(8, 12), Qt.point(13, 5), Qt.point(22, 2), Qt.point(31, 9), Qt.point(33, 13), Qt.point(27, 10), Qt.point(22, 13), Qt.point(16, 9), Qt.point(12, 13)] } } }
                }
            }
            Repeater { model: 40; Rectangle { required property int index; readonly property var d: { win.tick; return win.dust[index] } visible: d.a > 0.02; x: d.x - win.wx + win.sx; y: d.y; property real q: { win.tick; return win.dust[index].a } opacity: q; width: d.r * 2; height: width; radius: width / 2; color: "#eaf3ff" } }

            // ── сноубордист ── (0,0) — під дошкою
            Item {
                id: man
                x: win.sx; y: win.py - (win.down > 0 ? Math.max(5 * Math.abs(Math.sin(win.rot / 57.3)), -50 * Math.cos(win.rot / 57.3)) : 0)      // лежачи не тоне в снігу
                readonly property real c: win.tuck                                 // присід / групування
                Shape { preferredRendererType: Shape.CurveRenderer; ShapePath { strokeColor: "#ff5b4a"; strokeWidth: 5.4; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; PathPolyline { path: win.pts } } }
                Shape {
                    id: bodyS
                    preferredRendererType: Shape.CurveRenderer; rotation: win.rot; transformOrigin: Item.TopLeft
                    readonly property real c: man.c
                    readonly property real arm: win.air ? 1 : 0.25 + 0.25 * Math.sin(win.t * 2.4)
                    component Limb: ShapePath { fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin }
                    Limb { strokeWidth: 4.2; strokeColor: "#151b2e"; PathPolyline { path: [Qt.point(-27, -5.5), Qt.point(-21, -2.2), Qt.point(21, -2.2), Qt.point(28, -6)] } }
                    Limb { strokeWidth: 1.4; strokeColor: "#8fd0ff"; PathPolyline { path: [Qt.point(-26, -6.4), Qt.point(-20.5, -3.4), Qt.point(20.5, -3.4), Qt.point(27, -6.8)] } }
                    Limb { strokeWidth: 5; strokeColor: "#3a2a22"; PathPolyline { path: [Qt.point(-11, -6), Qt.point(-8, -6)] } }                                  // черевики
                    Limb { strokeWidth: 5; strokeColor: "#3a2a22"; PathPolyline { path: [Qt.point(10, -6), Qt.point(13.5, -6)] } }
                    Limb { strokeWidth: 6.2; strokeColor: "#26365e"; PathPolyline { path: [Qt.point(-10, -8), Qt.point(-13 - 2 * bodyS.c, -16 + 2 * bodyS.c), Qt.point(-4 - 3 * bodyS.c, -22 + 8 * bodyS.c)] } }
                    Limb { strokeWidth: 6.2; strokeColor: "#30457a"; PathPolyline { path: [Qt.point(11, -8), Qt.point(12 + 2 * bodyS.c, -17 + 3 * bodyS.c), Qt.point(-2 - 3 * bodyS.c, -22 + 8 * bodyS.c)] } }
                    Limb { strokeWidth: 4.6; strokeColor: "#c9822a"; PathPolyline { path: [Qt.point(1, -35 + 9 * bodyS.c), Qt.point(-9, -33 + 9 * bodyS.c), Qt.point(-17, -36 - 5 * bodyS.arm + 14 * bodyS.c)] } }      // задня рука
                    Limb { strokeWidth: 11; strokeColor: "#f2a33a"; PathPolyline { path: [Qt.point(-3 - 3 * bodyS.c, -23 + 8 * bodyS.c), Qt.point(1 + 3 * bodyS.c, -34 + 9 * bodyS.c)] } }
                    Limb { strokeWidth: 4.6; strokeColor: "#ffc062"; PathPolyline { path: [Qt.point(3, -35 + 9 * bodyS.c), Qt.point(12, -31 + 10 * bodyS.c), Qt.point(19 - 6 * bodyS.c, -35 - 4 * bodyS.arm + 24 * bodyS.c)] } }
                    Limb { strokeWidth: 12; strokeColor: "#ffd9b8"; PathPolyline { path: [Qt.point(4 + 4 * bodyS.c, -46 + 11 * bodyS.c), Qt.point(4.2 + 4 * bodyS.c, -46 + 11 * bodyS.c)] } }
                    Limb { strokeWidth: 7.5; strokeColor: "#4b6bd6"; PathPolyline { path: [Qt.point(0 + 4 * bodyS.c, -49.5 + 11 * bodyS.c), Qt.point(6.4 + 4 * bodyS.c, -50 + 11 * bodyS.c)] } }     // шапка
                    Limb { strokeWidth: 4.6; strokeColor: "#f4f8ff"; PathPolyline { path: [Qt.point(0.5 + 4 * bodyS.c, -55.5 + 11 * bodyS.c), Qt.point(0.9 + 4 * bodyS.c, -55.5 + 11 * bodyS.c)] } }
                    Limb { strokeWidth: 3.6; strokeColor: "#1b2340"; PathPolyline { path: [Qt.point(6.6 + 4 * bodyS.c, -45.6 + 11 * bodyS.c), Qt.point(9.4 + 4 * bodyS.c, -45.4 + 11 * bodyS.c)] } }     // окуляри
                    Limb { strokeWidth: 5; strokeColor: "#ff5b4a"; PathPolyline { path: [Qt.point(-1 + 4 * bodyS.c, -38.5 + 10 * bodyS.c), Qt.point(6 + 3 * bodyS.c, -38 + 10 * bodyS.c)] } }           // шарф на шиї
                    Limb { strokeWidth: 3; strokeColor: "#fff3c4"; PathPolyline { path: [Qt.point(9.2 + 4 * bodyS.c, -50.5 + 11 * bodyS.c), Qt.point(9.6 + 4 * bodyS.c, -50.5 + 11 * bodyS.c)] } }     // ліхтарик
                }
            }
            Text { id: yT; property real up: 0; x: Math.max(8, win.sx - width / 2); y: Math.min(120, win.py - 120) - 22 * up; text: win.shout; color: "#fff6dc"; font.family: S.dot; font.weight: Skin.headW; font.pixelSize: 20; style: Text.Outline; styleColor: "#a0081430"; opacity: 0
                   SequentialAnimation { id: yA; PropertyAction { target: yT; property: "up"; value: 0 } ParallelAnimation { NumberAnimation { target: yT; property: "opacity"; from: 0; to: 1; duration: 160 } NumberAnimation { target: yT; property: "up"; from: 0; to: 1; duration: 1500; easing.type: Easing.OutCubic } } NumberAnimation { target: yT; property: "opacity"; to: 0; duration: 420 } } }
            Row {
                x: 28; y: 292 - height; spacing: 16; opacity: win.play || ma.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 300 } }
                component Hud: Text { color: "#ffffff"; style: Text.Outline; styleColor: "#90102a5c"; font.family: S.digits; font.weight: Skin.numW; font.features: ({ "tnum": 1 }); font.pixelSize: 24; anchors.verticalCenter: parent.verticalCenter }
                Hud { visible: win.play; text: win.score }
                Hud { visible: win.play; text: "★ " + win.stars; font.pixelSize: 17; color: "#ffe7a3" }
                Hud { text: win.play ? (rd.best ? "рекорд " + rd.best : "") : "клік — стрибок, тримай — сальто" + (rd.best ? " · рекорд " + rd.best : ""); font.family: S.sans; font.pixelSize: 14 }
            }
        }
        MouseArea { id: ma; y: 110 * win.k; width: parent.width; height: parent.height - y; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton
                    onPressed: win.press(true); onReleased: win.held = false; onCanceled: win.held = false; onContainsMouseChanged: if (!containsMouse) idleT.restart() }
        onCoveredChanged: held = false
    }
}
