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
            const base = d * 1.0                     // лінія верхнього краю картки (сніг лежить на ній)
            const x0 = Math.max(2, r * 0.25) - 2, x1 = W - Math.max(2, r * 0.25) + 2
            // пухкі горбки: сума кількох синусоїд — плавно, без «зубців»
            const ph1 = rnd() * 6.28, ph2 = rnd() * 6.28, ph3 = rnd() * 6.28
            const f1 = 2 + Math.round(W / 260), f2 = f1 * 2 + 1, f3 = f1 * 5 + 2
            const top = x => {
                const t = (x - x0) / (x1 - x0)
                const edge = Math.min(1, Math.min(t, 1 - t) * (W / (r * 1.6 + 10)))        // до країв сніг тоншає й заокруглюється
                const bump = 0.55 + 0.22 * Math.sin(t * Math.PI * f1 + ph1) + 0.13 * Math.sin(t * Math.PI * f2 + ph2) + 0.06 * Math.sin(t * Math.PI * f3 + ph3)
                return base - d * bump * Math.pow(edge, 0.55)
            }
            const under = x => {                     // нижній край звисає м'якими «подушками»
                const t = (x - x0) / (x1 - x0)
                const edge = Math.min(1, Math.min(t, 1 - t) * (W / (r + 8)))
                return base + d * (0.18 + 0.16 * Math.max(0, Math.sin(t * Math.PI * (f1 + 3) + ph2))) * edge
            }
            const N = Math.max(24, Math.round(W / 6))
            c.beginPath()
            c.moveTo(x0, base)
            for (let i = 0; i <= N; i++) { const x = x0 + (x1 - x0) * i / N; c.lineTo(x, top(x)) }
            for (let i = N; i >= 0; i--) { const x = x0 + (x1 - x0) * i / N; c.lineTo(x, under(x)) }
            c.closePath()
            const g = c.createLinearGradient(0, base - d, 0, base + d * 0.5)
            g.addColorStop(0.0, "rgba(255,255,255,1)")
            g.addColorStop(0.55, "rgba(243,248,255,0.98)")
            g.addColorStop(1.0, "rgba(200,220,246,0.95)")
            c.fillStyle = g
            c.shadowColor = "rgba(110,150,220,0.45)"; c.shadowBlur = 6; c.shadowOffsetY = 1.5
            c.fill()
            c.shadowBlur = 0; c.shadowOffsetY = 0
            // світлий відблиск по гребеню
            c.beginPath()
            for (let i = 0; i <= N; i++) { const x = x0 + (x1 - x0) * i / N; if (i) c.lineTo(x, top(x) + 1); else c.moveTo(x, top(x) + 1) }
            c.strokeStyle = "rgba(255,255,255,0.9)"; c.lineWidth = 1; c.stroke()
            // бурульки: небагато, тонкі, прозорі
            const n = Math.max(1, Math.round(W / 140))
            for (let k = 0; k < n; k++) {
                const x = x0 + r + (x1 - x0 - 2 * r) * (k + 0.2 + rnd() * 0.6) / n
                const y = under(x) - 1, len = d * (0.8 + rnd() * 1.1), w = 2.2 + rnd() * 1.6
                const ig = c.createLinearGradient(0, y, 0, y + len)
                ig.addColorStop(0, "rgba(232,242,255,0.95)"); ig.addColorStop(1, "rgba(200,225,255,0.05)")
                c.beginPath(); c.moveTo(x - w, y); c.quadraticCurveTo(x - w * 0.3, y + len * 0.6, x, y + len)
                c.quadraticCurveTo(x + w * 0.3, y + len * 0.6, x + w, y); c.closePath()
                c.fillStyle = ig; c.fill()
                c.beginPath(); c.moveTo(x - w * 0.35, y + 1); c.lineTo(x - w * 0.1, y + len * 0.55)
                c.strokeStyle = "rgba(255,255,255,0.7)"; c.lineWidth = 0.8; c.stroke()
            }
            // блискітки
            c.fillStyle = "rgba(255,255,255,0.95)"
            for (let k = 0; k < Math.round(W / 45); k++) {
                const x = x0 + r + (x1 - x0 - 2 * r) * rnd(), y = top(x) + 2 + rnd() * d * 0.5
                c.beginPath(); c.arc(x, y, 0.7 + rnd() * 0.5, 0, Math.PI * 2); c.fill()
            }
        }
    }
}
