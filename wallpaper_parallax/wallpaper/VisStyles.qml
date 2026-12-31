import QtQuick
import QtQuick.Shapes

// no guitars were harmed
Item {
    id: ex
    required property var viz

    property var a: []
    property var b: []
    property var c: []
    property real phase: 0
    property bool moving: false

    property var gStrings: []
    property var gEnv: []
    property var gAvg: []
    readonly property int gCount: Math.max(1, Math.round(viz.num("guitar", "strings", 6)))
    property var gTipUp: []
    readonly property bool gIn: viz.guitarInward
    readonly property real gL: viz.guitarBleedL
    readonly property real gR: width - viz.guitarBleedR
    readonly property real gBarsW: Math.max(4, Math.min((gR - gL) * 0.45, viz.num("guitar", "barsWidth", 260)))
    readonly property real gBarsH: Math.min(viz.maxHeight, viz.num("guitar", "barsHeight", 200))
    readonly property real gSpan: bi ? gBarsH * 2 : gBarsH
    readonly property int gBars: Math.max(2, Math.min(viz.barCount, Math.round(viz.num("guitar", "bars", 20))))
    readonly property real gStep: (gIn ? gSpan : gBarsW) / gBars
    readonly property real gBarW: Math.max(1, gStep - viz.num("guitar", "barGap", 4))
    readonly property real gGap: viz.num("guitar", "stringGap", 34) > 0 ? viz.num("guitar", "stringGap", 34) : gSpan / gCount
    readonly property real gNut: Math.max(0, viz.num("guitar", "nut", 0))
    readonly property real gMid: bi ? base : base - gBarsH / 2
    readonly property real gX0: gL + gBarsW + 8
    readonly property real gX1: gR - gBarsW - 8
    readonly property string gColor: String(viz.opt("guitar", "color", ""))

    readonly property string st: viz.style
    readonly property bool bi: viz.bidirectional
    readonly property real base: bi ? height / 2 : height
    readonly property color c1: viz.freqMode ? viz.colorLow : viz.colorBottom
    readonly property color c2: viz.freqMode ? viz.colorHigh : viz.colorTop
    readonly property color cm: viz.mix(c1, c2, 0.5)

    readonly property real slot: width / viz.barCount
    readonly property real blockW: Math.max(1, slot - viz.num("blocks", "gapX", 2))
    readonly property real blockH: Math.max(1, viz.num("blocks", "height", 6))
    readonly property real blockGap: Math.max(1, viz.num("blocks", "gap", 3))
    readonly property real dotD: Math.max(2, Math.min(viz.num("dots", "size", 10), slot - 1))
    readonly property real dotGap: Math.max(1, viz.num("dots", "gap", 4))
    readonly property real stemW: Math.max(1, viz.num("lollipop", "stem", 2))
    readonly property real headD: Math.max(2, viz.num("lollipop", "head", 11))
    readonly property real ringR: Math.max(0, viz.num("circle", "radius", 170))

    function pt(x, y) { return Qt.point(x, y); }
    function dot(x, y) { return [pt(x, y), pt(x + 0.01, y)]; }

    function columns(v, minH) {
        const out = [], s = width / v.length;
        for (let i = 0; i < v.length; i++) {
            const x = (i + 0.5) * s, h = Math.max(minH, v[i] * viz.maxHeight);
            out.push([pt(x, base), pt(x, base - h)]);
            if (bi) out.push([pt(x, base), pt(x, base + h)]);
        }
        return out;
    }

    function resample(v, m) {
        const n = v.length, out = [];
        for (let j = 0; j < m; j++) {
            const from = Math.min(n - 1, Math.floor(j * n / m));
            const to = Math.max(from + 1, Math.floor((j + 1) * n / m));
            let s = 0;
            for (let i = from; i < to; i++) s += v[i];
            out.push(s / (to - from));
        }
        return out;
    }

    function buildGuitar(v, dt) {
        const lv = resample(v, gBars), r = gBarW / 2;
        const pk = viz.peaksOn && viz.peaks.length ? resample(viz.peaks, gBars) : [];
        const bars = [], caps = [], size = [];
        for (let i = 0; i < gBars; i++) {
            const full = gIn ? gBarsW : gBarsH;
            const h = size[i] = Math.max(r + 0.5, lv[i] * full);
            const d = pk.length && pk[i] > 0.01 ? Math.max(h, pk[i] * full) + viz.peakGap + viz.peakH / 2 : 0;
            if (gIn) {
                const y = gMid - gSpan / 2 + (i + 0.5) * gStep;
                const s0 = viz.guitarBleedL > 0 ? 0 : Math.min(r, h - r);
                const s1 = viz.guitarBleedR > 0 ? width : gR - Math.min(r, h - r);
                bars.push([pt(s0, y), pt(gL + h - r, y)], [pt(s1, y), pt(gR - h + r, y)]);
                if (d) caps.push([pt(gL + d, y - r), pt(gL + d, y + r)], [pt(gR - d, y - r), pt(gR - d, y + r)]);
            } else {
                const off = gBarsW - (i + 0.5) * gStep;
                for (const x of [off, width - off]) {
                    bars.push([pt(x, base - h + r), pt(x, bi ? base + h - r : base - Math.min(r, h - r))]);
                    if (d) {
                        caps.push([pt(x - r, base - d), pt(x + r, base - d)]);
                        if (bi) caps.push([pt(x - r, base + d), pt(x + r, base + d)]);
                    }
                }
            }
        }
        a = bars; b = caps;

        const jump = gCount > 1 ? Math.min(Math.max(1, Math.round(gGap / gStep)), Math.floor((gBars - 1) / (gCount - 1))) : 1;
        const first = Math.round((gBars - 1 - (gCount - 1) * jump) / 2);
        const tips = [];
        function place(k) {
            let y = gMid + (k - (gCount - 1) / 2) * gGap;
            if (gNut > 0) return { y: y, x0: gX0, x1: gX1 };
            if (gIn) {
                let i = first + k * jump;
                if (jump >= 1) y = gMid - gSpan / 2 + (i + 0.5) * gStep;
                else i = Math.max(0, Math.min(gBars - 1, Math.floor((y - gMid + gSpan / 2) / gStep)));
                const e = size[i] - Math.min(r, 2);
                return { y: y, x0: gL + e, x1: gR - e };
            }
            let i = 0;
            while (i < gBars && size[i] < Math.abs(y - base)) i++;
            const want = gBarsW - ((i < gBars ? i : 0) + 0.5) * gStep;
            const was = gTipUp[k] === undefined ? want : gTipUp[k];
            tips[k] = was + (want - was) * Math.min(1, dt / 80);
            return { y: y, x0: tips[k], x1: width - tips[k] };
        }

        const bands = resample(v, gCount);
        const amp = viz.num("guitar", "amplitude", 28), speed = viz.num("guitar", "speed", 28);
        const waves = Math.max(1, Math.round(viz.num("guitar", "waves", 2)));
        const sens = viz.num("guitar", "sensitivity", 4), hum = viz.num("guitar", "hum", 0.2);
        const fade = Math.exp(-dt / Math.max(30, viz.num("guitar", "decayMs", 450)));
        const env = [], avg = [], lines = [];
        const P = Math.max(16, Math.round(viz.num("guitar", "points", 90)));
        let mv = false;
        for (let k = 0; k < gCount; k++) {
            const old = gAvg[k] === undefined ? bands[k] : gAvg[k];
            const hit = Math.min(1, Math.max(0, bands[k] - old) * sens);
            env[k] = Math.max((gEnv[k] || 0) * fade, hit);
            avg[k] = old + (bands[k] - old) * Math.min(1, dt / 250);
            const A = amp * Math.min(1, env[k] + bands[k] * hum);
            if (A > 0.2) mv = true;
            const p = place(k), y = p.y, len = p.x1 - p.x0;
            const m = waves + k, w = phase * speed * (1 + k * 0.12);
            const s1 = Math.sin(w) * 0.75, s2 = Math.sin(w * 1.7 + k) * 0.25;
            const line = [];
            for (let i = 0; i < P; i++) {
                const t = i / (P - 1);
                line.push(pt(p.x0 + t * len, y + A * (s1 * Math.sin(Math.PI * m * t) + s2 * Math.sin(Math.PI * (m + 1) * t))));
            }
            lines.push(line);
        }
        gEnv = env; gAvg = avg; gStrings = lines; gTipUp = tips; moving = mv;
    }

    function ribbon(v, points, k) {
        const line = viz.smoothLine(v, Math.min(points, v.length), viz.waveSmooth);
        const top = [], bot = [];
        for (let i = 0; i < line.length; i++) {
            const x = i / (line.length - 1) * width, h = Math.min(1, line[i]) * viz.maxHeight * k + 2;
            top.push(pt(x, base - h));
            bot.push(pt(x, base + (bi ? h : 0)));
        }
        return top.concat(bot.reverse());
    }

    function build(v, dt) {
        const n = v.length;
        if (n < 2) return;
        phase += dt / 1000;
        moving = false;

        if (st === "guitar") {
            buildGuitar(v, dt);
        } else if (st === "blocks") {
            a = columns(v, blockH);
        } else if (st === "dots") {
            a = columns(v, 1);
        } else if (st === "lollipop") {
            const stems = columns(v, 1);
            a = stems;
            b = stems.map(s => dot(s[1].x, s[1].y));
        } else if (st === "circle") {
            const out = [], cx = width / 2, cy = height / 2;
            const turn = phase * viz.num("circle", "spin", 6) * Math.PI / 180;
            const R = ringR * (1 + viz.pulse * viz.pulseScale);
            for (let j = 0; j < n; j++) {
                const i = j < n / 2 ? j * 2 : (n - 1 - j) * 2 + 1;
                const an = j / n * Math.PI * 2 - Math.PI / 2 + turn;
                const r2 = R + Math.max(3, v[i] * viz.maxHeight);
                out.push([pt(cx + Math.cos(an) * R, cy + Math.sin(an) * R),
                          pt(cx + Math.cos(an) * r2, cy + Math.sin(an) * r2)]);
            }
            a = out;
        } else if (st === "ribbons") {
            a = ribbon(v, viz.wavePoints, 1.0);
            b = ribbon(v, Math.round(viz.wavePoints / 3), 0.75);
            c = ribbon(v, Math.round(viz.wavePoints / 6), 0.5);
        } else if (st === "strings") {
            const m = Math.round(viz.num("strings", "points", 240));
            const speed = viz.num("strings", "speed", 6);
            const waves = viz.num("strings", "waves", 14);
            const src = viz.smoothLine(v, Math.min(32, n), 8);
            const lines = [[], [], []];
            for (let i = 0; i < m; i++) {
                const t = i / (m - 1);
                const amp = src[Math.round(t * (src.length - 1))] * viz.maxHeight * Math.min(1, 6 * Math.min(t, 1 - t));
                for (let k = 0; k < 3; k++)
                    lines[k].push(pt(t * width, base - amp * (1 - k * 0.25)
                                  * Math.sin(t * Math.PI * 2 * waves * (1 + k * 0.3) - phase * speed + k * 2)));
            }
            a = lines[0]; b = lines[1]; c = lines[2];
        }
    }

    LinearGradient {
        id: grad
        x1: 0
        y1: ex.viz.freqMode ? 0 : ex.base
        x2: ex.viz.freqMode ? ex.width : 0
        y2: ex.viz.freqMode ? 0 : ex.base - ex.viz.maxHeight
        spread: ex.viz.freqMode ? ShapeGradient.PadSpread : ShapeGradient.ReflectSpread
        GradientStop { position: 0; color: ex.c1 }
        GradientStop { position: 1; color: ex.c2 }
    }

    component Stroke: Shape {
        property alias paths: multi.paths
        property alias line: sp
        anchors.fill: parent
        opacity: ex.viz.barsOpacity
        ShapePath {
            id: sp
            fillColor: "transparent"
            strokeColor: ex.c2
            capStyle: ShapePath.RoundCap
            PathMultiline { id: multi }
        }
    }

    Stroke {
        visible: ex.st === "blocks"
        paths: visible ? ex.a : []
        line.strokeWidth: ex.blockW
        line.strokeGradient: grad
        line.capStyle: ShapePath.FlatCap
        line.strokeStyle: ShapePath.DashLine
        line.dashPattern: [ex.blockH / ex.blockW, ex.blockGap / ex.blockW]
    }
    Stroke {
        visible: ex.st === "dots"
        paths: visible ? ex.a : []
        line.strokeWidth: ex.dotD
        line.strokeGradient: grad
        line.strokeStyle: ShapePath.DashLine
        line.dashPattern: [0.001, (ex.dotD + ex.dotGap) / ex.dotD]
    }
    Stroke {
        visible: ex.st === "lollipop"
        paths: visible ? ex.a : []
        line.strokeWidth: ex.stemW
        line.strokeGradient: grad
    }
    Stroke {
        visible: ex.st === "lollipop"
        paths: visible ? ex.b : []
        line.strokeWidth: ex.headD
        line.strokeGradient: grad
    }
    Stroke {
        visible: ex.st === "circle"
        paths: visible ? ex.a : []
        line.strokeWidth: Math.max(1, ex.viz.num("circle", "lineWidth", 4))
        line.strokeGradient: LinearGradient {
            x1: 0; y1: 0; x2: ex.width; y2: ex.height
            GradientStop { position: 0.25; color: ex.c1 }
            GradientStop { position: 0.75; color: ex.c2 }
        }
    }
    LinearGradient {
        id: gGrad
        x1: 0; y1: ex.base; x2: 0; y2: ex.base - ex.gBarsH
        spread: ShapeGradient.ReflectSpread
        GradientStop { position: 0; color: ex.c1 }
        GradientStop { position: 1; color: ex.c2 }
    }
    LinearGradient {
        id: gFreq
        x1: 0; y1: 0; x2: ex.width; y2: 0
        GradientStop { position: 0; color: ex.c2 }
        GradientStop { position: ex.gBarsW / Math.max(1, ex.width); color: ex.c1 }
        GradientStop { position: 1 - ex.gBarsW / Math.max(1, ex.width); color: ex.c1 }
        GradientStop { position: 1; color: ex.c2 }
    }
    LinearGradient {
        id: gGradIn
        readonly property real k: ex.gBarsW / Math.max(1, ex.gR - ex.gL)
        x1: ex.gL; y1: 0; x2: ex.gR; y2: 0
        GradientStop { position: 0; color: ex.c1 }
        GradientStop { position: gGradIn.k; color: ex.c2 }
        GradientStop { position: 1 - gGradIn.k; color: ex.c2 }
        GradientStop { position: 1; color: ex.c1 }
    }
    LinearGradient {
        id: gFreqIn
        x1: 0; y1: ex.gMid - ex.gSpan / 2; x2: 0; y2: ex.gMid + ex.gSpan / 2
        GradientStop { position: 0; color: ex.c1 }
        GradientStop { position: 1; color: ex.c2 }
    }
    Stroke {
        visible: ex.st === "guitar"
        paths: visible ? ex.a : []
        line.strokeWidth: ex.gBarW
        line.strokeGradient: ex.viz.freqMode ? (ex.gIn ? gFreqIn : gFreq) : (ex.gIn ? gGradIn : gGrad)
    }
    Stroke {
        visible: ex.st === "guitar" && ex.viz.peaksOn
        opacity: ex.viz.peakOpacity
        paths: visible ? ex.b : []
        line.strokeWidth: ex.viz.peakH
        line.capStyle: ShapePath.FlatCap
        line.strokeColor: ex.viz.peakColorStr.length ? ex.viz.peakColorStr : ex.c2
        line.strokeGradient: ex.viz.freqMode && !ex.viz.peakColorStr.length ? (ex.gIn ? gFreqIn : gFreq) : null
    }
    Repeater {
        model: ex.st === "guitar" && ex.gNut > 0 ? [ex.gX0, ex.gX1] : []
        Rectangle {
            required property real modelData
            x: modelData - width / 2
            y: ex.gMid - height / 2
            width: ex.gNut
            height: (ex.gCount - 1) * ex.gGap + 24
            radius: width / 2
            color: ex.gColor.length ? ex.gColor : ex.c2
            opacity: ex.viz.barsOpacity
        }
    }
    Repeater {
        model: ex.st === "guitar" ? ex.gCount : 0
        Shape {
            id: gs
            required property int index
            readonly property real t: ex.gCount > 1 ? index / (ex.gCount - 1) : 0
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: ex.viz.num("guitar", "opacity", 0.95)
            ShapePath {
                fillColor: "transparent"
                strokeWidth: ex.viz.num("guitar", "thick", 4) * (1 - gs.t) + ex.viz.num("guitar", "thin", 1.5) * gs.t
                strokeColor: ex.gColor.length ? ex.gColor
                           : ex.viz.freqMode ? ex.viz.mix(ex.c1, ex.c2, gs.t) : ex.c2
                joinStyle: ShapePath.RoundJoin
                capStyle: ShapePath.RoundCap
                PathPolyline { path: ex.gStrings[gs.index] || [] }
            }
        }
    }

    Shape {
        anchors.fill: parent
        visible: ex.st === "ribbons"
        opacity: ex.viz.barsOpacity
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"; strokeWidth: -1
            fillColor: ex.viz.withAlpha(ex.c1, 0.45)
            PathPolyline { path: ex.st === "ribbons" ? ex.a : [] }
        }
        ShapePath {
            strokeColor: "transparent"; strokeWidth: -1
            fillColor: ex.viz.withAlpha(ex.cm, 0.55)
            PathPolyline { path: ex.st === "ribbons" ? ex.b : [] }
        }
        ShapePath {
            strokeColor: "transparent"; strokeWidth: -1
            fillColor: ex.viz.withAlpha(ex.c2, 0.65)
            PathPolyline { path: ex.st === "ribbons" ? ex.c : [] }
        }
    }

    Shape {
        anchors.fill: parent
        visible: ex.st === "strings"
        opacity: ex.viz.barsOpacity
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"; strokeColor: ex.c2; strokeWidth: 3
            joinStyle: ShapePath.RoundJoin
            PathPolyline { path: ex.st === "strings" ? ex.a : [] }
        }
        ShapePath {
            fillColor: "transparent"; strokeColor: ex.cm; strokeWidth: 2
            joinStyle: ShapePath.RoundJoin
            PathPolyline { path: ex.st === "strings" ? ex.b : [] }
        }
        ShapePath {
            fillColor: "transparent"; strokeColor: ex.viz.withAlpha(ex.c1, 0.8); strokeWidth: 1.5
            joinStyle: ShapePath.RoundJoin
            PathPolyline { path: ex.st === "strings" ? ex.c : [] }
        }
    }
}
