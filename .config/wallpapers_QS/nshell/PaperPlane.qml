import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Shapes

// Тема «Небо й хмари»: паперовий літачок. Схопи, розмахнись і відпусти — полетить по-справжньому (підйомна сила, опір, вітер) і рахує метри.
// Нове сповіщення — літачок сам пролітає через небо. Рекорд запам'ятовується.
// Два вікна: маленьке в кутку (тут літачок чекає й ловить руку) і повноекранне — воно з'являється лише на час польоту, тож у спокої не коштує нічого.
Scope {
    id: pp
    property real best: 0
    property real dist: 0
    property string note: ""
    readonly property var scr: Sh.screens[0]
    readonly property real sw: scr ? scr.width : 1920
    readonly property real sh: scr ? scr.height : 1080
    readonly property var mon: Hyprland.monitors.values.find(m => scr && m.name === scr.name) || null
    readonly property bool covered: !!mon && !!mon.activeWorkspace && mon.activeWorkspace.toplevels.values.length > 0
    readonly property bool live: !covered && Stat.profile !== "power-saver"
    readonly property real hx: sw - 170
    readonly property real hy: sh - 170
    property real px: hx; property real py: hy; property real rot: -14            // де літачок, координати екрана
    property bool air: false; property bool held: false; property bool over: false
    property real vx: 0; property real vy: 0; property real age: 0
    readonly property bool moving: air || held || back.running
    property bool flying: false                                                  // окремо від moving: поява вікна посеред обчислення зациклювала прив'язку
    function sync() { flying = moving }
    onMovingChanged: Qt.callLater(sync)
    property bool swapped: false                                                 // велике вікно вже на екрані — маленьке ховає свою копію
    onFlyingChanged: if (flying) swapT.restart(); else { swapT.stop(); swapped = false }
    Timer { id: swapT; interval: 90; onTriggered: pp.swapped = true }

    FileView { id: mem; path: S.home + "/.cache/nshell-plane"; blockLoading: true; printErrors: false }
    Component.onCompleted: best = Number(mem.text()) || 0
    IpcHandler { target: "plane"; function fly(): void { if (pp.live && !pp.flying) pp.launch(-1150, -420) } }
    Connections { target: Sh; function onFx(ev) { if (pp.live && !pp.flying && (ev === "notify" || ev === "unlock" || ev === "theme" || ev === "usb-in")) pp.launch(-1150, -420) } }
    function home() { px = Qt.binding(() => pp.hx); py = Qt.binding(() => pp.hy); rot = -14 }
    function launch(a, b) { vx = a; vy = b; age = 0; dist = 0; note = ""; back.stop(); air = true; Sh.tool(["sfx", "toy"]) }
    function land() { const d = Math.round(dist); if (d > best) { best = d; mem.setText(String(d)); note = Tr.t("Рекорд — ") + d + Tr.t(" м!"); Sh.tool(["sfx", "toy2"]) } else note = d + Tr.t(" м · рекорд ") + best + Tr.t(" м"); noteT.restart(); back.restart(); air = false }
    onCoveredChanged: if (covered && flying) { back.stop(); air = false; held = false; home() }
    Timer { id: noteT; interval: 4200; onTriggered: pp.note = "" }
    FrameAnimation {
        running: pp.air
        onTriggered: {
            const dt = Math.min(0.033, frameTime); pp.age += dt
            const v = Math.hypot(pp.vx, pp.vy), lift = Math.min(520, v * 0.50) * (0.75 + 0.35 * Math.sin(pp.age * 1.9))      // планер: набирає — гальмує — пірнає
            pp.vy += (430 - lift) * dt; pp.vx *= 1 - 0.13 * dt; pp.vy *= 1 - 0.55 * dt
            pp.px += pp.vx * dt; pp.py += pp.vy * dt; pp.dist += v * dt / 24
            pp.rot = Math.max(-62, Math.min(62, Math.atan2(pp.vy, Math.abs(pp.vx)) * 180 / Math.PI))
            if (pp.px < -130) pp.px = pp.sw + 20; else if (pp.px > pp.sw + 130) pp.px = -110           // облетів навколо світу
            if (pp.py < -60) { pp.py = -60; pp.vy = Math.abs(pp.vy) * 0.4 }
            if (pp.py > pp.sh - 96 || pp.age > 26) pp.land()
        }
    }
    SequentialAnimation {
        id: back
        PauseAnimation { duration: 1500 }
        ParallelAnimation {
            NumberAnimation { target: pp; property: "px"; to: pp.hx; duration: 1700; easing.type: Easing.InOutCubic }
            NumberAnimation { target: pp; property: "rot"; to: -14; duration: 1700; easing.type: Easing.InOutCubic }
            SequentialAnimation { NumberAnimation { target: pp; property: "py"; to: pp.hy - 190; duration: 850; easing.type: Easing.OutQuad } NumberAnimation { target: pp; property: "py"; to: pp.hy; duration: 850; easing.type: Easing.InOutQuad } }
        }
        onFinished: pp.home()
    }

    // рука: однакова в обох вікнах; ox, oy — де на екрані кут вікна
    component Hand: MouseArea {
        property real ox: 0; property real oy: 0
        property var tr: []
        hoverEnabled: true; preventStealing: true; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        onContainsMouseChanged: pp.over = containsMouse
        function at(m) { const p = mapToItem(null, m.x, m.y); return [p.x + ox, p.y + oy, Date.now()] }
        onPressed: m => { back.stop(); pp.air = false; pp.held = true; pp.note = ""; tr = [at(m)]; gx = tr[0][0] - pp.px; gy = tr[0][1] - pp.py }
        property real gx: 0; property real gy: 0
        onPositionChanged: m => { if (!pressed) return; const p = at(m); pp.px = p[0] - gx; pp.py = p[1] - gy; tr.push(p); while (tr.length > 2 && p[2] - tr[0][2] > 110) tr.shift() }
        onCanceled: { pp.held = false; back.restart() }
        onReleased: {
            const a = tr[0], b = tr[tr.length - 1], dt = Math.max(0.016, (b[2] - a[2]) / 1000)
            if (tr.length < 2 || Math.hypot(b[0] - a[0], b[1] - a[1]) < 6 && Math.abs(pp.px - pp.hx) < 8) pp.launch(-900 - Math.random() * 300, -380)      // просто клік — летить сам
            else { let x = (b[0] - a[0]) / dt, y = (b[1] - a[1]) / dt; const v = Math.hypot(x, y); if (v > 2400) { x *= 2400 / v; y *= 2400 / v } if (v < 160) back.restart(); else pp.launch(x, y) }
            pp.held = false
        }
    }
    component Paper: Item {
        id: pa
        property real ox: 0; property real oy: 0
        x: pp.px - ox; y: pp.py - oy; width: 96; height: 64
        transform: [Scale { origin.x: 48; xScale: pp.air && pp.vx > 0 ? 1 : -1 }, Rotation { origin.x: 48; origin.y: 32; angle: (pp.vx > 0 && pp.air ? 1 : -1) * pp.rot }]
        scale: pp.over && !pp.air ? 1.07 : 1; Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
        Shape { anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeWidth: -1; fillColor: "#b9c8e2"; PathPolyline { path: [Qt.point(94, 30), Qt.point(30, 40), Qt.point(36, 60), Qt.point(94, 30)] } }
            ShapePath { strokeWidth: -1; fillColor: "#dfe8f6"; PathPolyline { path: [Qt.point(94, 30), Qt.point(22, 30), Qt.point(36, 60), Qt.point(94, 30)] } }
            ShapePath { strokeWidth: -1; fillGradient: LinearGradient { x1: 0; y1: 6; x2: 94; y2: 34; GradientStop { position: 0; color: "#ffffff" } GradientStop { position: 1; color: "#f2dfee" } } PathPolyline { path: [Qt.point(94, 30), Qt.point(2, 6), Qt.point(24, 32), Qt.point(94, 30)] } }
            ShapePath { strokeWidth: 1; strokeColor: "#90a3c4"; fillColor: "transparent"; PathPolyline { path: [Qt.point(94, 30), Qt.point(24, 32), Qt.point(36, 60)] } } }
    }
    component Label: T {
        property real ox: 0; property real oy: 0
        x: Math.max(12, Math.min(pp.sw - width - 12, pp.px + 48 - width / 2)) - ox; y: pp.py - 30 - oy; style: Text.Outline; styleColor: "#70102040"; font.weight: Font.DemiBold
        text: pp.air ? Math.round(pp.dist) + Tr.t(" м") : pp.note || Tr.t("схопи й кинь")
        opacity: pp.air || pp.note || pp.over ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 240 } }
    }

    PanelWindow {
        id: idle
        screen: pp.scr; color: "transparent"; exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom; WlrLayershell.namespace: "nshell-toy"
        anchors { right: true; bottom: true } implicitWidth: 340; implicitHeight: 280
        readonly property real ox: pp.sw - width; readonly property real oy: pp.sh - height
        mask: Region { x: idleHand.x; y: idleHand.y; width: pp.flying && !pp.held ? 0 : idleHand.width; height: idleHand.height }
        Paper { ox: idle.ox; oy: idle.oy; visible: !pp.swapped }
        Label { ox: idle.ox; oy: idle.oy; visible: !pp.swapped }
        Hand { id: idleHand; ox: idle.ox; oy: idle.oy; x: pp.hx - idle.ox - 14; y: pp.hy - idle.oy - 14; width: 124; height: 92 }
    }
    PanelWindow {
        id: sky
        visible: pp.flying; screen: pp.scr; color: "transparent"; exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom; WlrLayershell.namespace: "nshell-toy"
        anchors { top: true; left: true; right: true; bottom: true }
        mask: Region { x: Math.round(skyHand.x); y: Math.round(skyHand.y); width: idleHand.pressed ? 0 : skyHand.width; height: skyHand.height }
        Paper {} Label {}
        Hand { id: skyHand; x: pp.px - 14; y: pp.py - 14; width: 124; height: 92 }      // спіймати можна й у польоті
    }
}
