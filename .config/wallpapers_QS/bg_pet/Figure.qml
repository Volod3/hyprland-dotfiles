import QtQuick
import QtQuick.Effects

// Мамбо з готових анімацій cast/mambo/ (tools/pet-build). Намальовані рухи показує як є; під тему — сяйво (glow), яскравість (shade) і відтінок (tint) кольору теми.
Item {
    id: sp
    property var skin: ({})
    property string mood: "idle"
    property real speed: 0
    property real swing: 0
    property real gaze: 0
    property real gazeUp: 0
    property real glow: 0
    property real shade: 1
    property real tint: 0
    property color accent: "#ffffff"
    property int beat: 520
    property real clock: 0
    property var now: ({ tall: 1, wide: 1, lift: 0, lean: 0 })
    readonly property var moods: skin.moods || ({})
    readonly property var kin: ({ flit: ["air", "walk"], dance: ["dance", "joy"], joy: ["joy", "dance"], dizzy: ["land", "sit"], held: ["held", "air"], air: ["air", "held"], sleep: ["sleep", "sit"], walk: ["walk"],
                                  pat: ["pat", "joy"], bonk: ["bonk", "air"], sit: ["sit"], cheer: ["cheer", "joy"], trip: ["trip", "dizzy"], look: ["look"], run: ["run", "walk"], yawn: ["yawn", "sleep"] })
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
        layer.enabled: sp.glow > 0 || sp.shade !== 1 || sp.tint > 0
        layer.sourceRect: Qt.rect(-width * 0.6, -height * 0.25, width * 2.2, height * 1.35)        // кадри бувають ширші за фігурку
        layer.effect: MultiEffect {
            shadowEnabled: sp.glow > 0; shadowColor: sp.accent; shadowOpacity: Math.min(1, sp.glow); shadowBlur: 0.6; shadowScale: 1.02; shadowHorizontalOffset: 0; shadowVerticalOffset: 0
            brightness: sp.shade - 1; colorization: sp.tint; colorizationColor: sp.accent
        }
        transform: [Scale { origin.x: sp.width / 2; origin.y: sp.height * 0.976; xScale: sp.now.wide * (sp.skin.left ? -1 : 1); yScale: sp.now.tall },
                    Rotation { origin.x: sp.width / 2; origin.y: sp.height * 0.976; angle: sp.now.lean }, Translate { y: sp.now.lift * sp.height }]
        AnimatedImage {
            width: sp.pic.w * sp.k; height: sp.pic.h * sp.k; x: sp.width / 2 - (sp.pic.ax ?? sp.pic.w / 2) * sp.k; y: sp.height * 0.976 - (sp.pic.ay ?? sp.pic.h) * sp.k
            source: sp.pic.file && sp.skin.dir ? Qt.resolvedUrl(sp.skin.dir + sp.pic.file) + "?" + (sp.skin.stamp || 0) : ""
            playing: sp.visible && !sp.pic.still; cache: false; smooth: true; mipmap: true
        }
    }
}
