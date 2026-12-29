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
    property real drip: 0             // 1 — сніг нависає над краєм картки краплями

    x: target && target !== parent ? target.x : 0
    y: (target && target !== parent ? target.y : 0) - depth * (drip > 0 ? 1.15 : 0.45)
    width: target ? target.width : 0
    height: depth * 2.6 + radius * 0.6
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
            // замети: кілька пологих горбів різної ширини, до країв сходять на нуль
            const humps = []
            for (let hx = x0 + rnd() * 30; hx < x1; hx += 34 + rnd() * 60) humps.push([hx, 26 + rnd() * 44, 0.35 + rnd() * 0.65])
            const noise = x => { let m = 0; for (const h of humps) { const u = (x - h[0]) / h[1]; m = Math.max(m, h[2] * Math.exp(-u * u)) + 0.18 * h[2] * Math.exp(-u * u) } return Math.min(1, m) }
            const fade = x => { const e = Math.min(1, Math.max(0, Math.min(x - x0, x1 - x) / (r * 2.0))); return Math.sin(e * Math.PI / 2) }
            const top = x => base + arc(x) - d * (cap.drip > 0 ? 0.36 + 0.62 * noise(x) : 0.66 + 0.17 * Math.sin(x / w1 * 6.28 + ph1) + 0.10 * Math.sin(x / w2 * 6.28 + ph2) + 0.04 * Math.sin(x / w3 * 6.28 + ph3)) * fade(x)
            // нижній край: сніг нависає над карткою нерівно, місцями краплею
            const drops = []
            if (cap.drip > 0) for (let k = x0 + r * 1.6; k < x1 - r * 1.6; k += 46 + rnd() * 90) drops.push([k, 7 + rnd() * 9, 2.5 + rnd() * 5.5])
            const under = x => { let v = 3; if (cap.drip > 0) { v = 1 + 2.2 * fade(x) + 1.3 * Math.sin(x / w2 * 9 + ph1) * fade(x); for (const q of drops) { const u = (x - q[0]) / q[1]; v += q[2] * cap.drip * Math.exp(-u * u) } } return base + arc(x) + v }
            const N = Math.max(24, Math.round(W / 2))
            c.beginPath()
            c.moveTo(x0, under(x0))
            for (let i = 0; i <= N; i++) { const x = x0 + (x1 - x0) * i / N; c.lineTo(x, top(x)) }
            for (let i = N; i >= 0; i--) { const x = x0 + (x1 - x0) * i / N; c.lineTo(x, under(x)) }
            c.closePath()
            const g = c.createLinearGradient(0, base - d, 0, base + d * 0.8)
            g.addColorStop(0.0, "rgba(255,255,255,1)")
            g.addColorStop(0.55, "rgba(243,248,255,0.98)")
            g.addColorStop(1.0, "rgba(200,220,246,0.95)")
            c.fillStyle = g
            c.shadowColor = cap.drip > 0 ? "rgba(8,16,40,0.55)" : "rgba(110,150,220,0.45)"; c.shadowBlur = cap.drip > 0 ? 6 : 4; c.shadowOffsetY = cap.drip > 0 ? 2 : 0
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
