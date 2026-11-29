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
    y: (target && target !== parent ? target.y : 0) - depth * 0.55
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
            let s = cap.seed
            const rnd = () => { s = (s * 9301 + 49297) % 233280; return s / 233280 }
            // нерівний верх снігу + кілька «бурульок» знизу
            const top = []
            const n = Math.max(6, Math.round(W / 22))
            for (let i = 0; i <= n; i++) top.push(d * (0.15 + 0.55 * rnd()))
            const x0 = r * 0.35, x1 = W - r * 0.35
            const px = i => x0 + (x1 - x0) * i / n
            c.beginPath()
            c.moveTo(x0, d * 0.95)
            c.quadraticCurveTo(x0 - r * 0.15, d * 0.55, px(0), top[0])
            for (let i = 0; i < n; i++) {
                const mx = (px(i) + px(i + 1)) / 2
                c.quadraticCurveTo(px(i), top[i] - d * 0.25, mx, (top[i] + top[i + 1]) / 2)
            }
            c.quadraticCurveTo(x1 + r * 0.15, d * 0.55, x1, d * 0.95)
            // нижній край з бурульками
            for (let i = n; i > 0; i--) {
                const xa = px(i), xb = px(i - 1)
                if (rnd() < 0.22) {
                    const xm = (xa + xb) / 2, len = d * (0.5 + 1.1 * rnd())
                    c.lineTo(xm + 3, d * 1.05)
                    c.quadraticCurveTo(xm + 1, d * 1.05 + len, xm, d * 1.05 + len)
                    c.quadraticCurveTo(xm - 1, d * 1.05 + len, xm - 3, d * 1.05)
                } else {
                    c.quadraticCurveTo((xa + xb) / 2, d * (1.0 + 0.25 * rnd()), xb, d * 1.0)
                }
            }
            c.closePath()
            const g = c.createLinearGradient(0, 0, 0, d * 1.6)
            g.addColorStop(0.0, "rgba(255,255,255,0.97)")
            g.addColorStop(0.65, "rgba(236,244,255,0.95)")
            g.addColorStop(1.0, "rgba(190,214,245,0.85)")
            c.fillStyle = g
            c.shadowColor = "rgba(150,190,255,0.35)"
            c.shadowBlur = 4
            c.fill()
            // блиск
            c.shadowBlur = 0
            c.fillStyle = "rgba(255,255,255,0.9)"
            for (let i = 0; i < n; i += 2) {
                c.beginPath(); c.arc(px(i) + 4, top[i] + d * 0.25, 0.9, 0, Math.PI * 2); c.fill()
            }
        }
    }
}
