import QtQuick

Canvas {
    id: fx

    required property var spec

    readonly property real bw: Math.max(0, Number(spec.width))
    readonly property real rad: Math.max(0, Number(spec.radius))

    function rgba(c, a) {
        const q = Qt.color(c)
        return "rgba(" + Math.round(q.r * 255) + "," + Math.round(q.g * 255) + "," + Math.round(q.b * 255) + "," + (q.a * a) + ")"
    }

    function rr(ctx, x, y, w, h, r) {
        r = Math.max(0, Math.min(r, w / 2, h / 2))
        ctx.beginPath()
        ctx.moveTo(x + r, y)
        ctx.arcTo(x + w, y, x + w, y + h, r)
        ctx.arcTo(x + w, y + h, x, y + h, r)
        ctx.arcTo(x, y + h, x, y, r)
        ctx.arcTo(x, y, x + w, y, r)
        ctx.closePath()
    }

    function strokeStyle(ctx) {
        const op = Number(spec.opacity)
        if (!spec.color2) return rgba(spec.color, op)
        const a = Number(spec.angle) * Math.PI / 180
        const cx = width / 2, cy = height / 2
        const len = (Math.abs(width * Math.cos(a)) + Math.abs(height * Math.sin(a))) / 2
        const g = ctx.createLinearGradient(cx - Math.cos(a) * len, cy - Math.sin(a) * len,
                                           cx + Math.cos(a) * len, cy + Math.sin(a) * len)
        g.addColorStop(0, rgba(spec.color, op))
        g.addColorStop(1, rgba(spec.color2, op))
        return g
    }

    // no shadowBlur here, it looked great and lagged even better
    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        if (width <= 0 || height <= 0) return

        const glow = Math.round(Number(spec.glow))
        if (glow > 0) {
            const ga = Number(spec.glowOpacity)
            ctx.lineWidth = 1
            for (let i = 0; i < glow; i++) {
                const k = 1 - i / glow
                ctx.strokeStyle = rgba(spec.glowColor, ga * k * k)
                const o = bw + i + 0.5
                rr(ctx, o, o, width - 2 * o, height - 2 * o, Math.max(0, rad - o))
                ctx.stroke()
            }
        }

        if (bw > 0) {
            ctx.lineWidth = bw
            ctx.strokeStyle = strokeStyle(ctx)
            rr(ctx, bw / 2, bw / 2, width - bw, height - bw, Math.max(0, rad - bw / 2))
            ctx.stroke()
        }
    }

    onSpecChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
}
