import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Particles
import QtQuick.Shapes

// ═══════════════════════════════════════════════════════════════════
//  Тема «Зоряні гори» — жива гора: оживає сама картинка на шпалерах, без окремої речі на столі.
//    курсор над горою — ліхтарик, світло лягає на схили        клік по схилу — сходить лавина
//    клік по небу — падає зірка, утримати — зорепад            табір унизу: висота вогню — заряд; клік — підкинути дров, утримати — погасити / запалити
//    три ліхтарики на стежці — альпіністи: щогодини починають знизу, рівно о новій годині вони на вершині й пускають ракету
//  Рельєф — shared/slopes.png (з карти глибини шпалер), лінія хребта — ridge. Рухається лише те, що ожило.
// ═══════════════════════════════════════════════════════════════════
Scope {
    id: al
    property real floor: 0                      // скільки пікселів знизу віддати сноубордисту
    readonly property var ridge: [0.728, 0.726, 0.72, 0.718, 0.713, 0.707, 0.698, 0.689, 0.685, 0.683, 0.648, 0.639, 0.627, 0.625, 0.624, 0.617, 0.613, 0.603, 0.594, 0.595, 0.601, 0.604, 0.595, 0.584, 0.573, 0.564, 0.553, 0.543, 0.513, 0.492, 0.468, 0.437, 0.435,
                                  0.441, 0.453, 0.47, 0.476, 0.48, 0.504, 0.523, 0.541, 0.553, 0.573, 0.579, 0.587, 0.594, 0.593, 0.594, 0.607, 0.625, 0.637, 0.645, 0.657, 0.668, 0.682, 0.698, 0.715, 0.734, 0.749, 0.767, 0.751, 0.759, 0.785, 0.79, 0.793]
    function top(u) { const q = Math.max(0, Math.min(63.999, u * 64)), i = Math.floor(q); return ridge[i] + (ridge[i + 1] - ridge[i]) * (q - i) }
    readonly property var path: [[0.640, 0.765], [0.612, 0.738], [0.622, 0.705], [0.590, 0.672], [0.598, 0.625], [0.566, 0.590], [0.553, 0.545], [0.530, 0.510], [0.522, 0.478], [0.4995, 0.440]]
    function along(k) { const q = Math.max(0, Math.min(0.9999, k)) * (path.length - 1), i = Math.floor(q), f = q - i; return [path[i][0] + (path[i + 1][0] - path[i][0]) * f, path[i][1] + (path[i + 1][1] - path[i][1]) * f] }
    IpcHandler { target: "mountain"; function star(): void { win.meteor(win.width * (0.25 + 0.5 * Math.random()), win.height * 0.2) } function avalanche(): void { win.slide(win.width * 0.58, win.height * 0.56) } function shower(): void { showerT.n = 16; showerT.start() } function fire(): void { win.lit = !win.lit } function flare(): void { win.flare() } }
    Connections { target: Sh; function onFx(ev) { if (!win.live) return; if (ev === "critical" || ev === "error") win.slide(win.width * (0.42 + 0.2 * Math.random()), win.height * 0.56); else win.meteor(win.width * (0.3 + 0.5 * Math.random()), win.height * (0.10 + 0.2 * Math.random())) } }
    PanelWindow {
        id: win
        screen: Sh.screens[0]; color: "transparent"; exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom; WlrLayershell.namespace: "nshell-toy"
        anchors { top: true; left: true; right: true; bottom: true }
        readonly property var mon: Hyprland.monitors.values.find(m => screen && m.name === screen.name) || null
        readonly property bool covered: !!mon && !!mon.activeWorkspace && mon.activeWorkspace.toplevels.values.length > 0
        readonly property bool live: !covered && Stat.profile !== "power-saver"
        readonly property real k: Math.max(0.6, height / 1080)
        readonly property bool song: Stat.player !== null       // картка плеєра на шпалерах лишається клікабельною
        mask: Region { width: win.covered ? 0 : win.width; height: win.covered ? 0 : win.height - Math.max(70, al.floor)
                       Region { intersection: Intersection.Subtract; x: win.width * 0.44; y: win.height * (al.floor > 0 ? 0.39 : 0.62); width: win.song ? win.width * 0.30 : 0; height: win.song ? win.height * (al.floor > 0 ? 0.36 : 0.38) : 0 } }
        property bool lit: true
        readonly property real base: 0.772                    // де стоїть табір (частка висоти)
        function onSlope(x, y) { return y > (al.top(x / width) + 0.012) * height }

        // ── ліхтарик ──
        Image { id: slopes; source: Qt.resolvedUrl("slopes.png"); visible: false; smooth: true; asynchronous: true }
        ShaderEffect {
            id: lamp
            property real cx: ma.mouseX
            property real cy: ma.mouseY
            Behavior on cx { SmoothedAnimation { velocity: -1; duration: 170 } } Behavior on cy { SmoothedAnimation { velocity: -1; duration: 170 } }
            property vector2d at: Qt.vector2d(cx, cy); property vector2d scr: Qt.vector2d(win.width, win.height); property vector2d sz: Qt.vector2d(width, height); property real t: camp.t; property var tex: slopes
            property real on: ma.containsMouse && win.onSlope(ma.mouseX, ma.mouseY + 90 * win.k) && slopes.status === Image.Ready ? 1 : 0
            Behavior on on { NumberAnimation { duration: 420 } }
            width: 720 * win.k; height: width; x: cx - width / 2; y: cy - height / 2; visible: on > 0
            fragmentShader: Qt.resolvedUrl("lamp.frag.qsb")
        }

        // ── табір ──
        ShaderEffect {
            id: camp
            width: 260; height: 200; transformOrigin: Item.Bottom; scale: 0.72 * win.k; x: win.width * 0.655 - width / 2; y: win.height * win.base - height
            property vector2d sz: Qt.vector2d(width, height); property real t: 0; property real bat: Stat.hasBat ? Stat.pct / 100 : 0.8; property real act: 0
            property real on: win.lit ? 1 : 0; Behavior on on { NumberAnimation { duration: 900; easing.type: Easing.InOutQuad } }
            property real hov: win.atCamp ? 1 : 0; Behavior on hov { NumberAnimation { duration: 300 } }
            property real beat: { const w = Stat.wave; return w.length ? Math.min(1, (w[0] + w[1] + w[2]) / 300) : 0 } Behavior on beat { NumberAnimation { duration: 90 } }
            NumberAnimation { id: logA; target: camp; property: "act"; from: 1; to: 0; duration: 2600; easing.type: Easing.OutQuad }
            fragmentShader: Qt.resolvedUrl("camp.frag.qsb")
            FrameAnimation { property real acc: 0; running: win.live && win.visible; onTriggered: { acc += Math.min(0.05, frameTime); if (acc < (ma.containsMouse && Stat.ac ? 0 : Stat.ac ? 0.015 : 0.031)) return; camp.t += acc; acc = 0 } }
        }
        // ── лавина ──
        Item {
        id: cloud; anchors.fill: parent; visible: slideT.running || slideT.tail > 0
        layer.enabled: visible; layer.effect: ShaderEffect { property vector2d sz: Qt.vector2d(width, height); fragmentShader: Qt.resolvedUrl("powder.frag.qsb") }
        ParticleSystem { id: ps; running: slideT.running || slideT.tail > 0; paused: !win.live }
        ImageParticle { system: ps; groups: ["fog"]; source: Qt.resolvedUrl("puff.png"); color: "#ffffff"; alpha: 0.26; alphaVariation: 0.10; rotationVariation: 180; rotationVelocityVariation: 26; entryEffect: ImageParticle.Fade }
        }
        ImageParticle { system: ps; groups: ["snow"]; source: Qt.resolvedUrl("puff.png"); color: "#dbe8ff"; alpha: 0.85; entryEffect: ImageParticle.None }
        component Front: Item {
            id: fr
            property real vx: 0; property real vy: 0; property bool on: false; property real pow: 1
            Emitter { system: ps; group: "fog"; enabled: fr.on; emitRate: 84 * fr.pow; lifeSpan: 2600; lifeSpanVariation: 900; size: 26 * win.k; sizeVariation: 16 * win.k; endSize: 96 * win.k * fr.pow; width: 30 * win.k; height: 14 * win.k; x: -15 * win.k; y: -8 * win.k
                      velocity: PointDirection { x: fr.vx * 0.42; y: fr.vy * 0.42 - 6; xVariation: 34 * win.k; yVariation: 20 * win.k } acceleration: PointDirection { x: -fr.vx * 0.12; y: -7 * win.k } }
            Emitter { system: ps; group: "snow"; enabled: fr.on; emitRate: 120 * fr.pow; lifeSpan: 900; lifeSpanVariation: 500; size: 5 * win.k; sizeVariation: 4 * win.k; endSize: 2; width: 34 * win.k; height: 10; x: -17 * win.k; y: -5
                      velocity: PointDirection { x: fr.vx * 0.9; y: fr.vy * 0.75 - 40 * win.k; xVariation: 90 * win.k; yVariation: 60 * win.k } acceleration: PointDirection { y: 190 * win.k } }
        }
        Repeater { id: fronts; model: 4; Front {} }
        function slide(x, y) {
            if (slideT.running) return
            const y0 = Math.max(y, (al.top(x / width) + 0.02) * height)
            for (let i = 0; i < 4; i++) { const f = fronts.itemAt(i); f.x = x + (i - 1.5) * 16 * k; f.y = y0 + Math.abs(i - 1.5) * 5; f.vx = 0; f.vy = 12; f.pow = 0.45; f.on = true }
            slideT.x0 = x; slideT.age = 0; slideT.tail = 1; slideT.start(); Sh.tool(["sfx", "avalanche"])
        }
        FrameAnimation {
            id: slideT
            property real age: 0; property real tail: 0; property real x0: 0
            running: false
            onTriggered: {
                const dt = Math.min(0.04, frameTime); age += dt; let any = false
                for (let i = 0; i < 4; i++) { const f = fronts.itemAt(i); if (!f.on) continue
                    // схил тягне від вершини вниз: борозни на горі розходяться променями
                    let dx = f.x / win.width - 0.4995, dy = f.y / win.height - 0.36; const l = Math.hypot(dx * 1.78, dy) || 1; dx = dx * 1.78 / l; dy = dy / l
                    const V = Math.min(330, 60 + age * 165) * win.k, wob = 0.25 * Math.sin(age * 2.6 + i * 1.9); f.vx += ((dx + wob) * V - f.vx) * 2.4 * dt; f.vy += (dy * V * 0.82 - f.vy) * 2.4 * dt; f.x += f.vx * dt; f.y += f.vy * dt; f.pow = Math.min(1, 0.45 + age * 0.5)
                    if (f.y > win.height * (0.775 + 0.012 * i) || age > 5) f.on = false; else any = true }
                if (!any) { stop(); tailT.restart() }
            }
        }
        Timer { id: tailT; interval: 3700; onTriggered: slideT.tail = 0 }

        // ── падучі зорі ──
        Component {
            id: metC
            Item {
                id: mt
                property real ang: 0; property real len: 260 * win.k; property real go: 0; property real dist: 520 * win.k; property color tone: "#ffffff"; property bool late: false
                readonly property real head: dist * Math.min(1, go * 1.25)
                rotation: ang; transformOrigin: Item.TopLeft; opacity: go < 0.12 ? go / 0.12 : go > 0.62 ? Math.max(0, (1 - go) / 0.38) : 1
                Rectangle { height: 3.2 * win.k; y: -height / 2; radius: height / 2; x: Math.max(0, mt.head - mt.len); width: mt.head - x; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#00a8c8ff" } GradientStop { position: 0.75; color: "#7ac4dcff" } GradientStop { position: 1; color: mt.tone } } }
                Image { source: Qt.resolvedUrl("puff.png"); width: 26 * win.k; height: width; x: mt.head - width / 2; y: -height / 2; opacity: 0.85 }
                Rectangle { width: 5 * win.k; height: width; radius: width / 2; x: mt.head - width / 2; y: -height / 2; color: "#ffffff" }
                NumberAnimation on go { from: 0; to: 1; duration: 900 + 500 * Math.random(); easing.type: Easing.OutQuad; onFinished: mt.destroy() }
            }
        }
        function meteor(x, y) { const a = 148 + Math.random() * 16, r = a * Math.PI / 180, d = (380 + Math.random() * 260) * k; metC.createObject(sky, { ang: a, dist: d, x: x - Math.cos(r) * d * 0.55, y: y - Math.sin(r) * d * 0.55, tone: ["#ffffff", "#dff0ff", "#fff0d8"][Math.floor(Math.random() * 3)] }) }
        Item { id: sky; anchors.fill: parent; layer.enabled: false }
        Timer { id: showerT; property int n: 0; interval: 130; repeat: true; onTriggered: { win.meteor(win.width * (0.12 + 0.86 * Math.random()), win.height * (0.05 + 0.34 * Math.random())); interval = 70 + Math.random() * 240; if (--n <= 0) stop() } }
        Timer { interval: 38000; repeat: true; running: win.live; onTriggered: { win.meteor(win.width * (0.15 + 0.8 * Math.random()), win.height * (0.05 + 0.28 * Math.random())); interval = 30000 + Math.random() * 60000 } }

        // ── альпіністи: стежка на годину ──
        SystemClock { id: clk; precision: SystemClock.Seconds; enabled: win.live; onDateChanged: { const m = date.getMinutes(), s = date.getSeconds(); if (m === 0 && s === 0) win.flare() } }
        readonly property real hour: (clk.date.getMinutes() * 60 + clk.date.getSeconds()) / 3600
        Repeater {
            model: 3
            Item {
                id: cl
                required property int index
                readonly property var p: al.along(win.hour - index * 0.022)
                x: p[0] * win.width; y: p[1] * win.height
                Behavior on x { NumberAnimation { duration: 1000 } } Behavior on y { NumberAnimation { duration: 1000 } }
                Shape { anchors.centerIn: parent; width: 34 * win.k; height: width; opacity: 0.62 + 0.2 * Math.sin(camp.t * 2.1 + cl.index * 2)
                    ShapePath { strokeWidth: -1; fillGradient: RadialGradient { centerX: 17 * win.k; centerY: 17 * win.k; focalX: centerX; focalY: centerY; centerRadius: 17 * win.k; GradientStop { position: 0; color: "#ffffc470" } GradientStop { position: 0.3; color: "#66ff9d3c" } GradientStop { position: 1; color: "#00ff8a20" } } PathRectangle { width: 34 * win.k; height: width } } }
                Rectangle { anchors.centerIn: parent; width: 4.6 * win.k; height: width; radius: width / 2; color: ["#ffd48a", "#ffe9c0", "#ffc46a"][cl.index] }
            }
        }
        function flare() { fl.y0 = 0; flA.restart(); Sh.tool(["sfx", "star"]) }
        Item {
            id: fl; property real y0: 0; property real glow: 0; x: 0.4995 * win.width; y: (0.44 - 0.16 * y0) * win.height; visible: glow > 0
            Image { source: Qt.resolvedUrl("puff.png"); anchors.centerIn: parent; width: 190 * win.k * (0.5 + 0.5 * fl.glow); height: width; opacity: 0.55 * fl.glow }
            Rectangle { anchors.centerIn: parent; width: 6 * win.k; height: width; radius: width / 2; color: "#ffb0a0"; opacity: fl.glow }
            SequentialAnimation { id: flA; PropertyAction { target: fl; property: "glow"; value: 1 } NumberAnimation { target: fl; property: "y0"; from: 0; to: 1; duration: 1500; easing.type: Easing.OutCubic } ParallelAnimation { NumberAnimation { target: fl; property: "glow"; to: 0; duration: 4200; easing.type: Easing.InQuad } NumberAnimation { target: fl; property: "y0"; to: 0.82; duration: 4200 } } }
        }

        readonly property bool atCamp: ma.containsMouse && Math.abs(ma.mouseX - width * 0.655) < 62 * k && ma.mouseY > height * base - 52 * k && ma.mouseY < height * base + 14 * k
        readonly property bool atTeam: { const p = al.along(hour - 0.022); return ma.containsMouse && Math.hypot(ma.mouseX - p[0] * width, ma.mouseY - p[1] * height) < 30 * k }
        component Tip: Rectangle {
            property string text: ""; property bool on: false; property real cx: 0; property real cy: 0
            width: tt.implicitWidth + 22; height: tt.implicitHeight + 10; radius: height / 2; x: Math.round(Math.max(12, Math.min(win.width - width - 12, cx - width / 2))); y: Math.round(cy - height)
            color: "#b00a1430"; border.width: 1; border.color: "#30c8dcff"; opacity: on ? 1 : 0; visible: opacity > 0; scale: on ? 1 : 0.94; Behavior on opacity { NumberAnimation { duration: 220 } } Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
            T { id: tt; anchors.centerIn: parent; text: parent.text; color: "#eef5ff"; font.pixelSize: S.px(12); font.weight: Font.Medium }
        }
        Tip { cx: win.width * 0.655; cy: win.height * win.base - 62 * win.k; on: win.atCamp; text: (Stat.hasBat ? "Заряд " + Stat.pct + " %" : "Табір") + " · " + (win.lit ? "клік — дрова, утримай — згасити" : "клік — запалити") }
        Tip { readonly property var p: al.along(win.hour - 0.022); cx: p[0] * win.width; cy: p[1] * win.height - 22 * win.k; on: win.atTeam; text: "до вершини " + Math.max(1, Math.ceil((1 - win.hour) * 60)) + " хв" }

        MouseArea {
            id: ma; anchors.fill: parent; hoverEnabled: true; pressAndHoldInterval: 420; z: -1
            cursorShape: win.atCamp ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: m => {
                if (win.atCamp) { if (!win.lit) win.lit = true; logA.restart(); Sh.tool(["sfx", "toy2"]) }
                else if (win.onSlope(m.x, m.y)) win.slide(m.x, m.y); else { win.meteor(m.x, m.y); Sh.tool(["sfx", "star"]) }
            }
            onPressAndHold: m => { if (win.atCamp) { win.lit = !win.lit; Sh.tool(["sfx", "toy"]) } else if (!win.onSlope(m.x, m.y)) { showerT.n = 22; showerT.start(); Sh.tool(["sfx", "toy2"]) } }
        }
    }
}
