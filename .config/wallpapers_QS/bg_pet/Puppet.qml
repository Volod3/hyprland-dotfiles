import QtQuick
import Quickshell.Io

// Лялька Люмки. Частини й точки обертання — у <skin>/rig.json (малює tools/themes/gen_lumka.py), рух — тут.
// Pal кличе tick(dt) стільки разів на секунду, скільки треба: у спокої рідко, у русі — на частоті екрана.
Item {
    id: pu
    property string skin: "lumka"
    property string mood: "idle"          // idle walk held air dance sleep joy wave dizzy flit talk
    property real speed: 0                // швидкість ходи, px/с
    property real swing: 0                // куди її хитає (прискорення), −1…1
    property real gaze: 0                 // куди дивиться по горизонталі, −1…1
    property real gazeUp: 0
    property real glow: 1                 // яскравість ліхтарика
    property int beat: 520
    property real clock: 0
    readonly property real k: height / 500
    readonly property var rig: { try { return JSON.parse(file.text()) } catch (e) { return ({ bones: {}, parts: [] }) } }
    readonly property var box: { const o = {}; for (const p of rig.parts) o[p.id] = p.box; return o }
    width: height * 0.8
    FileView { id: file; path: Qt.resolvedUrl(pu.skin + "/rig.json").toString().replace("file://", ""); blockLoading: true; watchChanges: true; onFileChanged: reload() }

    // поточна поза; aim — куди вона тягнеться. Кути в градусах, зсуви в одиницях полотна 400×500
    property var now: ({ lift: 0, lean: 0, wide: 1, tall: 1, nod: 0, headY: 0, fx: 0, fy: 0, ab: 0, af: 0, lb: 0, lf: 0, lbY: 0, lfY: 0, tail: 0, wing: 0, scarf: 0 })
    property var antenna: ({ a: 0, v: 0 })
    property real blinkAt: 2
    property real mouthAt: 0
    property string eyes: "open"
    property string mouth: "smile"
    readonly property var quick: ({ lb: 26, lf: 26, lbY: 30, lfY: 30, wing: 60, lift: 22 })

    function aim() {
        const t = clock, s = Math.sin, br = s(t * 2.1)
        const p = { lift: 0, lean: 0, wide: 1 - br * 0.008, tall: 1 + br * 0.012, nod: s(t * 0.7) * 1.6, headY: br * 1.6, fx: gaze * 9, fy: gazeUp * 6,
                    ab: 3 + br * 1.6, af: -3 - br * 1.6, lb: 0, lf: 0, lbY: 0, lfY: 0, tail: s(t * 1.3) * 5, wing: s(t * 3.1) * 4, scarf: s(t * 1.7) * 6 }
        if (mood === "walk") {
            const w = t * Math.max(6, Math.min(17, speed / 13)), a = s(w)
            p.lb = a * 27; p.lf = -a * 27; p.lbY = -Math.max(0, Math.cos(w)) * 15; p.lfY = -Math.max(0, -Math.cos(w)) * 15
            p.lift = -Math.abs(Math.cos(w)) * 8; p.lean = 4; p.nod = -2 + s(w * 2) * 1.8; p.ab = -a * 26; p.af = a * 26
            p.fx = 10; p.scarf = 14 + s(w * 2) * 9; p.tail = 8 + s(w) * 6
        } else if (mood === "held") {
            p.ab = -128 + s(t * 9) * 9; p.af = 128 - s(t * 9 + 1) * 9; p.lb = s(t * 7) * 13 - swing * 26; p.lf = s(t * 7 + 1.4) * 13 - swing * 26
            p.lbY = 5; p.lfY = 5; p.tall = 1.05; p.wide = 0.97; p.nod = -swing * 9; p.tail = -swing * 24; p.scarf = 30 + s(t * 6) * 10; p.wing = s(t * 26) * 20
        } else if (mood === "air") {
            p.ab = -96 + s(t * 14) * 20; p.af = 96 - s(t * 14) * 20; p.lb = 24; p.lf = -20; p.lbY = -8; p.lfY = -4; p.scarf = 42 + s(t * 18) * 12; p.wing = s(t * 34) * 24; p.tall = 1.03
        } else if (mood === "flit") {
            p.lift = s(t * 5) * 7; p.lean = 9; p.ab = 22; p.af = -14 + s(t * 5) * 6; p.lb = 20 + s(t * 5) * 5; p.lf = 32 + s(t * 5) * 5; p.lbY = -4; p.lfY = -10
            p.wing = s(t * 44) * 30; p.tail = 18 + s(t * 5) * 6; p.scarf = 34 + s(t * 9) * 10; p.fx = 9
        } else if (mood === "dance") {
            const b = t * 1000 / beat * Math.PI, a = s(b), h = Math.abs(s(b))
            p.lift = -h * 15; p.lean = a * 7; p.nod = -a * 10; p.headY = -h * 4; p.tall = 1 + (h - 0.5) * 0.045; p.wide = 1 - (h - 0.5) * 0.035
            const up = Math.floor(b / Math.PI / 8) % 2
            p.ab = up ? -118 + a * 24 : -34 + a * 34; p.af = up ? 118 + a * 24 : 34 + a * 34
            p.lb = a > 0 ? -12 * a : 0; p.lf = a < 0 ? -12 * a : 0; p.lbY = a > 0 ? -12 * a : 0; p.lfY = a < 0 ? 12 * a : 0
            p.tail = a * 22; p.scarf = a * 20; p.wing = s(b * 2) * 14; p.fx = a * 6
        } else if (mood === "sleep") {
            const z = s(t * 1.15)
            p.lift = 5; p.tall = 0.965 + z * 0.014; p.wide = 1.02 - z * 0.01; p.nod = 13 + z * 1.6; p.headY = 13 + z * 2.4; p.fy = 5; p.ab = 4; p.af = -4; p.tail = 2; p.wing = -9; p.scarf = 0
        } else if (mood === "joy") {
            const h = Math.abs(s(t * 8))
            p.lift = -h * 24; p.ab = -120 + s(t * 16) * 14; p.af = 120 - s(t * 16) * 14; p.tall = 1 + (h - 0.4) * 0.06; p.wide = 1 - (h - 0.4) * 0.05; p.wing = s(t * 30) * 22; p.nod = s(t * 8) * 5; p.lb = -h * 8; p.lf = h * 8
        } else if (mood === "wave") {
            p.af = 134 + s(t * 11) * 17; p.nod = -6; p.lean = 2; p.tail = s(t * 6) * 13
        } else if (mood === "talk") {
            p.nod = s(t * 3.2) * 4; p.ab = -24 + s(t * 2.6) * 15; p.af = 10 + s(t * 2.1 + 2) * 9; p.headY = s(t * 6.4) * 2
        } else if (mood === "dizzy") {
            p.nod = s(t * 5) * 13; p.headY = Math.cos(t * 5) * 4; p.lean = -s(t * 5) * 5; p.ab = 24 + s(t * 6) * 11; p.af = -24 + s(t * 6) * 11
        }
        return p
    }
    function face() {
        if (mood === "sleep") return ["shut", clock % 6 < 3 ? "oh" : "smile"]
        if (mood === "joy" || mood === "dance") return ["joy", "open"]
        if (mood === "held") return ["wide", "oh"]
        if (mood === "air") return ["wide", "open"]
        if (mood === "dizzy") return ["dizzy", "wave"]
        const talk = mood === "talk" ? (Math.floor(clock * 7) % 3 ? "open" : "smile") : mood === "wave" || mood === "flit" ? "open" : clock < mouthAt ? "oh" : "smile"
        return [clock > blinkAt && clock < blinkAt + 0.13 ? "shut" : "open", talk]
    }
    function gasp(sec) { mouthAt = clock + sec }
    function kick(v) { antenna.v += v }                 // поштовх: вусики гойднуться

    function tick(dt) {
        clock += dt
        if (clock > blinkAt + 0.13) blinkAt = clock + (Math.random() < 0.18 ? 0.12 : 1.6 + Math.random() * 3.6)
        const a = aim(), n = Object.assign({}, now)
        for (const q in a) n[q] += (a[q] - n[q]) * (1 - Math.exp(-dt * (quick[q] || 11)))
        // вусики — пружина, що відстає від голови
        const an = antenna, pull = -(n.nod + n.lean) * 1.3 - swing * 34 + n.lift * 0.4 + Math.sin(clock * 1.9) * 2.5
        for (let i = 0; i < 2; i++) { an.v += ((pull - an.a) * 190 - an.v * 9) * dt / 2; an.a += an.v * dt / 2 }
        an.a = Math.max(-34, Math.min(34, an.a)); antenna = an
        now = n; feel = an.a
        const f = face(); eyes = f[0]; mouth = f[1]
    }
    property real feel: 0

    component Bone: Item {
        property string of
        property real turn: 0
        property real dx: 0
        property real dy: 0
        readonly property var at: (pu.rig.bones[of] || ({ at: [200, 372] })).at
        width: 400; height: 500
        transform: [Rotation { origin.x: at[0]; origin.y: at[1]; angle: turn }, Translate { x: dx; y: dy }]
    }
    component Part: Image {
        property string of
        readonly property var b: pu.box[of] || [0, 0, 1, 1]
        x: b[0]; y: b[1]; width: b[2]; height: b[3]
        sourceSize: Qt.size(Math.ceil(b[2] * pu.k * 1.5), Math.ceil(b[3] * pu.k * 1.5))
        source: Qt.resolvedUrl(pu.skin + "/" + of + ".svg"); smooth: true; mipmap: true; asynchronous: false
    }
    component Head: Bone { of: "head"; turn: pu.now.nod; dy: pu.now.headY }
    component Trunk: Bone { of: "body"; turn: pu.now.lean; dy: pu.now.lift }

    Item {
        width: 400; height: 500; scale: pu.k; transformOrigin: Item.TopLeft
        Item {
            width: 400; height: 500
            transform: Scale { origin.x: 200; origin.y: 488; xScale: pu.now.wide; yScale: pu.now.tall }
            Trunk {
                Bone { of: "wingL2"; turn: pu.now.wing * 0.7; Part { of: "wing-ll" } }
                Bone { of: "wingR2"; turn: -pu.now.wing * 0.7; Part { of: "wing-lr" } }
                Bone { of: "wingL"; turn: pu.now.wing; Part { of: "wing-ul" } }
                Bone { of: "wingR"; turn: -pu.now.wing; Part { of: "wing-ur" } }
                Bone { of: "tail"; turn: pu.now.tail; Part { of: "halo"; opacity: pu.glow } Part { of: "tail" } }
                Head { Part { of: "hair-back" } }
            }
            Bone { of: "legB"; turn: pu.now.lb; dy: pu.now.lbY; Part { of: "leg-b" } }
            Bone { of: "legF"; turn: pu.now.lf; dy: pu.now.lfY; Part { of: "leg-f" } }
            Trunk {
                Bone { of: "armB"; turn: pu.now.ab; Part { of: "arm-b" } }
                Bone { of: "scarf"; turn: pu.now.scarf; Part { of: "scarf-tail" } }
                Part { of: "coat" }
                Part { of: "scarf" }
                Head {
                    Part { of: "head" }
                    Bone {
                        of: "face"; dx: pu.now.fx; dy: pu.now.fy
                        Repeater { model: ["smile", "open", "oh", "wave"]; Part { required property string modelData; of: "mouth-" + modelData; visible: pu.mouth === modelData } }
                        Repeater { model: ["open", "wide", "shut", "joy", "dizzy"]; Part { required property string modelData; of: "eyes-" + modelData; visible: pu.eyes === modelData } }
                    }
                    Part { of: "bangs" }
                    Bone { of: "face"; dx: pu.now.fx * 0.6; dy: pu.now.fy + (pu.eyes === "wide" ? -9 : pu.eyes === "shut" ? 3 : 0); Part { of: "brows" } }
                    Bone { of: "antL"; turn: pu.feel; Part { of: "antenna-l" } }
                    Bone { of: "antR"; turn: pu.feel * 0.85; Part { of: "antenna-r" } }
                    Part { of: "clip" }
                }
                Bone { of: "armF"; turn: pu.now.af; Part { of: "arm-f" } }
            }
        }
    }
}
