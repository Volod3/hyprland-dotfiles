import QtQuick

// Пет із готових анімацій: cast/<хто>/ (tools/pet-build) або own/ (tools/pet-skin). Намальовані рухи показує як є, просту картинку похитує, стискає й нахиляє.
Item {
    id: sp
    property var skin: ({})
    property string mood: "idle"
    property real speed: 0
    property real swing: 0
    property real gaze: 0
    property real gazeUp: 0
    property real glow: 1
    property int beat: 520
    property real clock: 0
    property var now: ({ tall: 1, wide: 1, lift: 0, lean: 0 })
    readonly property var moods: skin.moods || ({})
    readonly property var kin: ({ flit: ["air", "walk"], dance: ["dance", "joy"], joy: ["joy", "dance"], dizzy: ["land", "sit"], held: ["held", "air"], air: ["air", "held"], sleep: ["sleep", "sit"], walk: ["walk"] })
    readonly property string pick: moods[mood] ? mood : (kin[mood] || []).find(m => moods[m]) || "idle"
    readonly property var pic: moods[pick] || ({ w: 1, h: 1, file: "" })
    readonly property real k: height / (skin.tall || 420)
    width: height * 0.8
    function kick(v) {}
    function gasp(s) {}
    function tick(dt) {
        clock += dt; const t = clock, s = Math.sin, own = pick !== "idle"
        const p = { tall: 1 + s(t * 2.1) * 0.01, wide: 1 - s(t * 2.1) * 0.007, lift: 0, lean: 0 }
        if (skin.rendered && own || skin.rendered && mood === "idle") { p.tall = p.wide = 1; if (mood === "held") p.lean = -swing * 14 }   // рух уже є в кадрах
        else if (mood === "walk" && (!own || pic.still)) { const w = t * Math.max(6, Math.min(17, speed / 13)); p.lift = -Math.abs(s(w)) * 0.03; p.lean = s(w) * 4 }
        else if (mood === "dance" && !moods.dance) { const b = t * 1000 / beat * Math.PI; p.lift = -Math.abs(s(b)) * 0.05; p.lean = s(b) * 7; p.tall = 1 + (Math.abs(s(b)) - 0.5) * 0.06; p.wide = 2 - p.tall }
        else if (mood === "joy") { const h = Math.abs(s(t * 8)); p.lift = -h * 0.09; p.tall = 1 + (h - 0.4) * 0.07; p.wide = 2 - p.tall }
        else if (mood === "held") { p.tall = 1.05; p.wide = 0.97; p.lean = -swing * 10 + s(t * 7) * 2 }
        else if (mood === "flit") { p.lift = s(t * 5) * 0.03; p.lean = 9 }
        else if (mood === "dizzy") p.lean = s(t * 5) * 7
        else if (mood === "sleep") { p.tall = 0.97 + s(t * 1.15) * 0.015; p.wide = 2 - p.tall }
        else if (mood === "wave" || mood === "talk") p.lean = s(t * 6) * 3
        const n = Object.assign({}, now); for (const q in p) n[q] += (p[q] - n[q]) * (1 - Math.exp(-dt * 13)); now = n
    }
    Item {
        anchors.fill: parent
        transform: [Scale { origin.x: sp.width / 2; origin.y: sp.height * 0.976; xScale: sp.now.wide * (sp.skin.left ? -1 : 1); yScale: sp.now.tall },
                    Rotation { origin.x: sp.width / 2; origin.y: sp.height * 0.976; angle: sp.now.lean }, Translate { y: sp.now.lift * sp.height }]
        AnimatedImage {
            width: sp.pic.w * sp.k; height: sp.pic.h * sp.k; x: sp.width / 2 - (sp.pic.ax ?? sp.pic.w / 2) * sp.k; y: sp.height * 0.976 - (sp.pic.ay ?? sp.pic.h) * sp.k
            source: sp.pic.file ? Qt.resolvedUrl((sp.skin.dir || "own/") + sp.pic.file) + "?" + (sp.skin.stamp || 0) : ""
            playing: sp.visible && !sp.pic.still; cache: false; smooth: true; mipmap: true
        }
    }
}
