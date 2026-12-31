import QtQuick

// Дрібнота довкола пета: сердечка, ноти, «z» і вогники, на які Люмка розсипається й з яких збирається знову.
Item {
    id: s
    property point from
    property real size: 200
    property bool busy: false
    readonly property var glyph: ({ heart: "󰋑", note: "󰎇", z: "z" })
    readonly property var tint: ({ heart: ["#ff7d9c", "#ffb36b"], note: ["#ffd25e", "#7fe8cf"], z: ["#cfe9ff"], dot: ["#ffe58a", "#ffb52e", "#9cf0d6"] })
    property var live: []
    Component {
        id: bit
        Item {
            property string kind: "dot"
            property color tone: "#ffd25e"
            property real vx: 0
            property real vy: 0
            property real age: 0
            property real life: 1.4
            property real phase: Math.random() * 6
            property real big: 10
            property real gx: 0
            property real gy: 0
            Text { visible: parent.kind !== "dot"; anchors.centerIn: parent; text: s.glyph[parent.kind] || ""; color: parent.tone; font { pixelSize: parent.big; family: "JetBrainsMono Nerd Font"; bold: true } style: Text.Outline; styleColor: "#55101828" }
            Rectangle { visible: parent.kind === "dot"; anchors.centerIn: parent; width: parent.big * 3.2; height: width; radius: width / 2; color: parent.tone; opacity: 0.2 }
            Rectangle { visible: parent.kind === "dot"; anchors.centerIn: parent; width: parent.big; height: width; radius: width / 2; color: parent.tone }
        }
    }
    function add(p) { live.push(bit.createObject(s, p)); busy = true }
    function tone(k) { const l = tint[k]; return l[Math.floor(Math.random() * l.length)] }
    function burst(n, kind) {
        for (let i = 0; i < n; i++)
            add({ kind: kind, tone: tone(kind), x: from.x + (Math.random() - 0.5) * size * 0.5, y: from.y + (Math.random() - 0.5) * size * 0.2, vx: (Math.random() - 0.5) * 70, vy: -40 - Math.random() * 70, life: 1.2 + Math.random() * 0.8, big: size * (kind === "z" ? 0.11 : 0.09) * (0.8 + Math.random() * 0.5) })
    }
    function scatter(n, ax, ay) {
        for (let i = 0; i < n; i++) {
            const a = Math.random() * Math.PI * 2, v = 90 + Math.random() * 420
            add({ kind: "dot", tone: tone("dot"), x: from.x + Math.cos(a) * size * 0.12, y: from.y + Math.sin(a) * size * 0.2, vx: Math.cos(a) * v + ax * 0.12, vy: Math.sin(a) * v - Math.abs(ay) * 0.05, life: 4.2, big: size * (0.02 + Math.random() * 0.03) })
        }
    }
    function gather() { for (const b of live) if (b.kind === "dot") { b.life = b.age + 0.62; b.gx = 1; b.gy = 1 } }
    function step(dt) {
        const l = []
        for (const b of live) {
            b.age += dt
            if (b.age >= b.life) { b.destroy(); continue }
            if (b.kind !== "dot") { b.x += (b.vx + Math.sin(b.age * 4 + b.phase) * 22) * dt; b.y += b.vy * dt; b.opacity = Math.min(1, (b.life - b.age) * 2.2, b.age * 8); b.scale = Math.min(1, 0.4 + b.age * 4) }
            else if (b.gx) { const k = 1 - Math.exp(-dt * 9); b.x += (from.x - b.x) * k; b.y += (from.y - b.y) * k }
            else {                                          // розлітаються, гальмують і кружляють, як світлячки
                const d = Math.exp(-dt * 2.6); b.vx *= d; b.vy *= d
                b.x += (b.vx + Math.cos(b.age * 2.4 + b.phase) * 34) * dt; b.y += (b.vy + Math.sin(b.age * 3.1 + b.phase) * 30) * dt; b.opacity = 0.65 + 0.35 * Math.sin(b.age * 7 + b.phase)
            }
            l.push(b)
        }
        live = l; busy = l.length > 0
    }
}
