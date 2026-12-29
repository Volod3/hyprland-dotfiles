import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Shapes

// Тема «Небо й хмари»: паперовий літачок. Схопи, розмахнись і відпусти — полетить по-справжньому (підйомна сила, опір, вітер) і рахує метри.
// Нове сповіщення — літачок сам пролітає через небо. Рекорд запам'ятовується.
Scope {
    id: pp
    property real best: 0
    property real dist: 0
    property string note: ""
    FileView { id: mem; path: S.home + "/.cache/nshell-plane"; blockLoading: true; printErrors: false }
    Component.onCompleted: best = Number(mem.text()) || 0
    Connections { target: Sh; function onFx(ev) { if (win.live && !win.air && !grab.pressed && (ev === "notify" || ev === "unlock" || ev === "theme" || ev === "usb-in")) win.launch(-1150, -420) } }
    PanelWindow {
        id: win
        screen: Sh.screens[0]; color: "transparent"; exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom; WlrLayershell.namespace: "nshell-toy"
        anchors { top: true; left: true; right: true; bottom: true }
        readonly property var mon: Hyprland.monitors.values.find(m => screen && m.name === screen.name) || null
        readonly property bool covered: !!mon && !!mon.activeWorkspace && mon.activeWorkspace.toplevels.values.length > 0
        readonly property bool live: !covered && Stat.profile !== "power-saver"
        readonly property real hx: width - 170
        readonly property real hy: height - 170
        property bool air: false
        property real vx: 0; property real vy: 0; property real age: 0; property bool turned: false
        mask: Region { item: catcher }
        Item { id: catcher; x: grab.pressed ? 0 : plane.x - 14; y: grab.pressed ? 0 : plane.y - 14; width: grab.pressed ? win.width : 124; height: grab.pressed ? win.height : 92 }
        function launch(a, b) { vx = a; vy = b; age = 0; turned = false; pp.dist = 0; pp.note = ""; back.stop(); air = true; Sh.tool(["sfx", "toy"]) }
        function land() { air = false; const d = Math.round(pp.dist); if (d > pp.best) { pp.best = d; mem.setText(String(d)); pp.note = "Рекорд — " + d + " м!"; Sh.tool(["sfx", "toy2"]) } else pp.note = d + " м · рекорд " + pp.best + " м"; noteT.restart(); back.restart() }
        onCoveredChanged: if (covered && air) { air = false; plane.x = hx; plane.y = hy; plane.rot = -14 }
        Timer { id: noteT; interval: 4200; onTriggered: pp.note = "" }
        FrameAnimation {
            running: win.air
            onTriggered: {
                const dt = Math.min(0.033, frameTime), p = plane; win.age += dt
                const v = Math.hypot(win.vx, win.vy), lift = Math.min(520, v * 0.50) * (0.75 + 0.35 * Math.sin(win.age * 1.9))      // планер: набирає — гальмує — пірнає
                win.vy += (430 - lift) * dt; win.vx *= 1 - 0.13 * dt; win.vy *= 1 - 0.55 * dt
                p.x += win.vx * dt; p.y += win.vy * dt; pp.dist += v * dt / 24
                p.rot = Math.max(-62, Math.min(62, Math.atan2(win.vy, Math.abs(win.vx)) * 180 / Math.PI))
                if (p.x < -130) p.x = win.width + 20; else if (p.x > win.width + 130) p.x = -110           // облетів навколо світу
                if (p.y < -60) { p.y = -60; win.vy = Math.abs(win.vy) * 0.4 }
                if (p.y > win.height - 96 || win.age > 26) win.land()
            }
        }
        ParallelAnimation { id: back; PauseAnimation { duration: 10 }
            SequentialAnimation { PauseAnimation { duration: 1500 } ParallelAnimation {
                NumberAnimation { target: plane; property: "x"; to: win.hx; duration: 1700; easing.type: Easing.InOutCubic } NumberAnimation { target: plane; property: "rot"; to: -14; duration: 1700; easing.type: Easing.InOutCubic }
                SequentialAnimation { NumberAnimation { target: plane; property: "y"; to: win.hy - 190; duration: 850; easing.type: Easing.OutQuad } NumberAnimation { target: plane; property: "y"; to: win.hy; duration: 850; easing.type: Easing.InOutQuad } } } } }
        Item {
            id: plane; width: 96; height: 64
            property real rot: -14
            Component.onCompleted: { x = Qt.binding(() => win.hx); y = Qt.binding(() => win.hy) }
            transform: [Scale { origin.x: 48; xScale: win.vx < 0 && (win.air || back.running) || !win.air ? -1 : 1 }, Rotation { origin.x: 48; origin.y: 32; angle: (win.vx > 0 && win.air ? 1 : -1) * plane.rot }]
            scale: grab.containsMouse && !win.air ? 1.07 : 1; Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
            Shape { anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeWidth: -1; fillColor: "#b9c8e2"; PathPolyline { path: [Qt.point(94, 30), Qt.point(30, 40), Qt.point(36, 60), Qt.point(94, 30)] } }
                ShapePath { strokeWidth: -1; fillColor: "#dfe8f6"; PathPolyline { path: [Qt.point(94, 30), Qt.point(22, 30), Qt.point(36, 60), Qt.point(94, 30)] } }
                ShapePath { strokeWidth: -1; fillGradient: LinearGradient { x1: 0; y1: 6; x2: 94; y2: 34; GradientStop { position: 0; color: "#ffffff" } GradientStop { position: 1; color: "#f2dfee" } } PathPolyline { path: [Qt.point(94, 30), Qt.point(2, 6), Qt.point(24, 32), Qt.point(94, 30)] } }
                ShapePath { strokeWidth: 1; strokeColor: "#90a3c4"; fillColor: "transparent"; PathPolyline { path: [Qt.point(94, 30), Qt.point(24, 32), Qt.point(36, 60)] } } }
        }
        T { x: Math.max(12, Math.min(win.width - width - 12, plane.x + 48 - width / 2)); y: plane.y - 30; text: win.air ? Math.round(pp.dist) + " м" : pp.note || "схопи й кинь"; style: Text.Outline; styleColor: "#70102040"; font.weight: Font.DemiBold
            opacity: win.air || pp.note || grab.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 240 } } }
        MouseArea {
            id: grab; x: catcher.x; y: catcher.y; width: catcher.width; height: catcher.height; hoverEnabled: true; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property var tr: []
            preventStealing: true
            onPressed: m => { back.stop(); win.air = false; tr = []; pp.note = "" }
            onPositionChanged: m => { if (!pressed) return; const p = mapToItem(win.contentItem, m.x, m.y), t = Date.now(); if (tr.length > 0) { plane.x += p.x - tr[tr.length - 1][0]; plane.y += p.y - tr[tr.length - 1][1] } tr.push([p.x, p.y, t]); while (tr.length > 2 && t - tr[0][2] > 110) tr.shift() }
            onReleased: { if (tr.length < 2) { win.vx = -1; win.launch(-900 - Math.random() * 300, -380); return } const a = tr[0], b = tr[tr.length - 1], dt = Math.max(0.016, (b[2] - a[2]) / 1000)
                          let x = (b[0] - a[0]) / dt, y = (b[1] - a[1]) / dt; const v = Math.hypot(x, y); if (v > 2400) { x *= 2400 / v; y *= 2400 / v } if (v < 160) { back.restart(); return } win.launch(x, y) }
        }
    }
}
