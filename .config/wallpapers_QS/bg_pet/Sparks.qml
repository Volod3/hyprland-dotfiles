import QtQuick

// Дрібнота довкола пета: сердечка, ноти, «z», зірочки. Зірочки після удару кружляють над головою.
// accent — колір теми: ним підфарбовано частину сердечок і зірочок.
Item {
    id: s
    property point from
    property point head
    property real size: 200
    property color accent: "#ffffff"
    property bool busy: false
    readonly property var glyph: ({ heart: "󰋑", note: "󰎇", z: "z", star: "󰓎" })
    readonly property var tint: ({ heart: ["#ff7d9c", "#ffb36b", "#ff9ec4"], note: ["#ffd25e", "#7fe8cf"], z: ["#cfe9ff"], star: ["#ffe27a", "#fff2b8"] })
    property var live: []
    Component {
        id: bit
        Text {
            property string kind: "heart"
            property real vx: 0
            property real vy: 0
            property real age: 0
            property real life: 1.4
            property real phase: Math.random() * 6
            property real big: 10
            property real orbit: 0                          // >0 — кружляє над головою (радіус)
            text: s.glyph[kind] || ""
            font { pixelSize: big; family: "JetBrainsMono Nerd Font"; bold: true }
            style: Text.Outline; styleColor: "#55101828"
        }
    }
    function add(p) { const b = bit.createObject(s, p); b.x -= b.width / 2; b.y -= b.height / 2; live.push(b); busy = true }
    function tone(k) { const l = tint[k]; return Math.random() < 0.3 && k !== "z" ? accent : l[Math.floor(Math.random() * l.length)] }
    function burst(n, kind) {
        for (let i = 0; i < n; i++)
            add({ kind: kind, color: tone(kind), x: from.x + (Math.random() - 0.5) * size * 0.5, y: from.y + (Math.random() - 0.5) * size * 0.2, vx: (Math.random() - 0.5) * 70, vy: -40 - Math.random() * 70, life: 1.2 + Math.random() * 0.8, big: size * (kind === "z" ? 0.11 : 0.09) * (0.8 + Math.random() * 0.5) })
    }
    function orbit(n, sec) {
        for (const b of live) if (b.orbit) b.life = Math.min(b.life, b.age + 0.2)
        for (let i = 0; i < n; i++) add({ kind: "star", color: tone("star"), x: head.x, y: head.y, orbit: size * 0.2, phase: i / n * Math.PI * 2, life: sec, big: size * 0.085 })
    }
    function step(dt) {
        const l = []
        for (const b of live) {
            b.age += dt
            if (b.age >= b.life) { b.destroy(); continue }
            if (b.orbit) {                                  // еліпс над головою, ближні зірочки більші
                const a = b.age * 5.2 + b.phase, z = Math.sin(a)
                b.x = head.x + Math.cos(a) * b.orbit - b.width / 2; b.y = head.y + z * b.orbit * 0.28 - b.height / 2
                b.scale = 0.75 + 0.3 * (z + 1) / 2; b.z = z; b.opacity = Math.min(1, (b.life - b.age) * 3, b.age * 6)
            } else {
                b.x += (b.vx + Math.sin(b.age * 4 + b.phase) * 22) * dt; b.y += b.vy * dt
                b.opacity = Math.min(1, (b.life - b.age) * 2.2, b.age * 8); b.scale = Math.min(1, 0.4 + b.age * 4)
            }
            l.push(b)
        }
        live = l; busy = l.length > 0
    }
}
