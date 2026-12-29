import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Снігова шапка на верхньому краї картки / панелі (зимовий режим).
//  SnowCap { target: card; radius: 18; active: tc.winter }  — кладеться поверх картки, мишу не перехоплює.
// ═══════════════════════════════════════════════════════════════════
Item {
    id: cap
    property Item target: parent
    property real radius: 16          // радіус кутів картки — шапка не вилазить за них
    property bool active: false
    property real depth: 9            // товщина снігу
    property int seed: 7

    x: target && target !== parent ? target.x : 0
    y: (target && target !== parent ? target.y : 0) - depth * 0.45
    width: target ? target.width : 0
    height: depth * 2.6
    z: 1000
    enabled: false                    // кліки проходять крізь
    opacity: active ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }

    Canvas {
        id: cv
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
        onPaint: {
            const c = getContext("2d"); c.reset()
            const W = width, d = cap.depth, r = cap.radius
            let sd = cap.seed * 7919 + 13
            const rnd = () => { sd = (sd * 16807) % 2147483647; return sd / 2147483647 }
            const base = d * 1.15                    // верхній край вікна
            const x0 = r * 0.42, x1 = W - r * 0.42
            const arc = x => { const e = Math.min(x, W - x); return e >= r ? 0 : r - Math.sqrt(Math.max(0, r * r - (r - e) * (r - e))) }      // кут вікна
            const ph1 = rnd() * 6.28, ph2 = rnd() * 6.28, ph3 = rnd() * 6.28
            const w1 = 210 + rnd() * 60, w2 = 92 + rnd() * 20, w3 = 41
            const top = x => {
                const e = Math.min(1, Math.min(x - x0, x1 - x) / (r * 2.2))
                const bump = 0.66 + 0.17 * Math.sin(x / w1 * 6.28 + ph1) + 0.10 * Math.sin(x / w2 * 6.28 + ph2) + 0.04 * Math.sin(x / w3 * 6.28 + ph3)
                return base + arc(x) - d * bump * Math.sin(Math.max(0, e) * Math.PI / 2)
            }
            const under = x => base + arc(x) + 3     // ховається за вікном
            const N = Math.max(24, Math.round(W / 3))
            c.beginPath()
            c.moveTo(x0, under(x0))
            for (let i = 0; i <= N; i++) { const x = x0 + (x1 - x0) * i / N; c.lineTo(x, top(x)) }
            for (let i = N; i >= 0; i--) { const x = x0 + (x1 - x0) * i / N; c.lineTo(x, under(x)) }
            c.closePath()
            const g = c.createLinearGradient(0, base - d, 0, base + d * 0.5)
            g.addColorStop(0.0, "rgba(255,255,255,1)")
            g.addColorStop(0.55, "rgba(243,248,255,0.98)")
            g.addColorStop(1.0, "rgba(200,220,246,0.95)")
            c.fillStyle = g
            c.shadowColor = "rgba(110,150,220,0.45)"; c.shadowBlur = 4; c.shadowOffsetY = 0
            c.fill()
            c.shadowBlur = 0; c.shadowOffsetY = 0
            // світлий відблиск по гребеню
            c.beginPath()
            for (let i = 0; i <= N; i++) { const x = x0 + (x1 - x0) * i / N; if (i) c.lineTo(x, top(x) + 1); else c.moveTo(x, top(x) + 1) }
            c.strokeStyle = "rgba(255,255,255,0.9)"; c.lineWidth = 1; c.stroke()
            // блискітки
            c.fillStyle = "rgba(255,255,255,0.95)"
            for (let k = 0; k < Math.round(W / 70); k++) {
                const x = x0 + r + (x1 - x0 - 2 * r) * rnd(), y = top(x) + 2 + rnd() * d * 0.5
                c.beginPath(); c.arc(x, y, 0.7 + rnd() * 0.5, 0, Math.PI * 2); c.fill()
            }
        }
    }
}
