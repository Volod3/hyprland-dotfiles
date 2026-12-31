import Quickshell.Io
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// settings.json -> visualizer
// best viewed with loud music
Item {
    id: root

    required property var cfg
    required property var parallax

    function opt(g, k, d) {
        const o = cfg[g];
        return (o !== undefined && o !== null && o[k] !== undefined) ? o[k] : d;
    }
    function num(g, k, d) { const v = Number(opt(g, k, d)); return isNaN(v) ? d : v; }

    readonly property var extraStyles: ["blocks", "dots", "lollipop", "circle", "ribbons", "strings", "guitar"]
    readonly property string style: {
        const s = String(cfg.style || "bars");
        return s === "wave" || extraStyles.indexOf(s) >= 0 ? s : "bars";
    }
    readonly property bool waveStyle: style === "wave"
    readonly property bool extraStyle: extraStyles.indexOf(style) >= 0
    readonly property bool guitarStyle: style === "guitar"
    readonly property bool guitarInward: String(opt("guitar", "direction", "inward")) !== "up"
    readonly property real guitarL: num("guitar", "left", 0)
    readonly property real guitarR: num("guitar", "right", 0)
    readonly property real guitarBleedL: guitarInward && guitarL <= 0 ? Math.max(0, num("guitar", "bleed", 100)) : 0
    readonly property real guitarBleedR: guitarInward && guitarR <= 0 ? Math.max(0, num("guitar", "bleed", 100)) : 0
    readonly property bool circleStyle: style === "circle"
    readonly property bool capsStyle: ["bars", "blocks", "dots", "lollipop"].indexOf(style) >= 0
    readonly property real circleSize: 2 * (num("circle", "radius", 170) * (1 + pulseScale) + maxHeight * 1.1)

    readonly property int barCount: Math.max(1, Math.round(opt("bars", "count", 64)))
    readonly property bool bidirectional: opt("bars", "bidirectional", false) === true
    readonly property real maxHeight: opt("bars", "maxHeight", 300)
    readonly property real spacing: opt("bars", "spacing", 2)
    readonly property real overflow: opt("bars", "overflow", 0)
    readonly property real offsetY: opt("bars", "offsetY", 0)
    readonly property real radiusMax: opt("bars", "radius", 6)
    readonly property real barsOpacity: opt("bars", "opacity", 0.8)
    readonly property real gain: opt("bars", "gain", 1.0)
    readonly property int barAnimMs: Math.max(0, num("bars", "animMs", 50))

    readonly property bool freqMode: String(opt("bars", "colorMode", "height")) === "frequency"
    readonly property color colorTop: opt("bars", "colorTop", "#00ccff")
    readonly property color colorBottom: opt("bars", "colorBottom", "#000066")
    readonly property color colorLow: opt("bars", "colorLow", "#f2b48c")
    readonly property color colorHigh: opt("bars", "colorHigh", "#5ec4d8")
    readonly property real edgeOpacity: num("bars", "edgeOpacity", 1.0)
    readonly property real centerOpacity: num("bars", "centerOpacity", 0.45)

    readonly property int wavePoints: Math.max(4, Math.round(num("wave", "points", 64)))
    readonly property int waveSmooth: Math.max(1, Math.round(num("wave", "smooth", 6)))
    readonly property real waveFillOpacity: num("wave", "fillOpacity", 0.55)
    readonly property real waveLineWidth: num("wave", "lineWidth", 2)
    readonly property real waveLineOpacity: num("wave", "lineOpacity", 1.0)

    readonly property bool peaksOn: opt("peaks", "enabled", false) === true
    readonly property real peakH: Math.max(1, num("peaks", "height", 3))
    readonly property real peakGap: num("peaks", "gap", 2)
    readonly property real peakOpacity: num("peaks", "opacity", 0.9)
    readonly property string peakColorStr: String(opt("peaks", "color", ""))
    readonly property real peakHoldMs: Math.max(0, num("peaks", "holdMs", 300))
    readonly property real peakFall: Math.max(0.01, num("peaks", "fallSpeed", 0.6))

    readonly property bool pulseOn: opt("pulse", "enabled", false) === true
    readonly property real pulseBands: Math.max(0.01, Math.min(1, num("pulse", "bands", 0.12)))
    readonly property real pulseMin: num("pulse", "minLevel", 0.5)
    readonly property real pulseJump: num("pulse", "sensitivity", 10)
    readonly property real pulseDecay: Math.max(30, num("pulse", "decayMs", 220))
    readonly property real pulseMinGap: Math.max(0, num("pulse", "minGapMs", 120))
    readonly property real pulseGlow: num("pulse", "glowBoost", 0.8)
    readonly property real pulseScale: num("pulse", "scaleBoost", 0.08)

    readonly property bool silenceOn: opt("silence", "enabled", false) === true
    readonly property real silenceThr: num("silence", "threshold", 2)
    readonly property real silenceDelay: Math.max(0, num("silence", "delayMs", 1500))
    readonly property int silenceFade: Math.max(0, num("silence", "fadeMs", 800))

    readonly property bool scrollOn: opt("scroll", "enabled", false) === true
    readonly property string scrollDir: String(opt("scroll", "direction", "left"))
    readonly property real scrollSpeed: Math.max(1, Number(opt("scroll", "speed", 60)))
    readonly property string scrollSource: String(opt("scroll", "source", "average"))
    readonly property int scrollBands: Math.max(4, Math.round(opt("scroll", "bands", 16)))
    readonly property real scrollGain: Number(opt("scroll", "gain", 1.0))
    readonly property real scrollFloor: Math.max(0, Math.min(95, Number(opt("scroll", "floor", 45))))
    readonly property bool scrollHalf: scrollDir === "center" || scrollDir === "edges"

    property real current: 0
    property var trail: []

    function frameValue(v) {
        if (!v.length) return 0;
        if (scrollSource === "peak") return Math.max.apply(null, v);
        const n = scrollSource === "bass" ? Math.max(1, Math.round(v.length / 4)) : v.length;
        let s = 0;
        for (let i = 0; i < n; i++) s += v[i];
        return s / n;
    }

    function step() {
        const n = scrollHalf ? Math.ceil(barCount / 2) : barCount;
        const tr = trail.length === n ? trail.slice() : new Array(n).fill(0);
        const v = Math.max(0, current - scrollFloor) / (100 - scrollFloor) * 100 * scrollGain;
        if (scrollDir === "right" || scrollDir === "center") { tr.pop(); tr.unshift(v); }
        else { tr.shift(); tr.push(v); }
        trail = tr;
        levels = scrollHalf ? tr.slice().reverse().concat(tr).slice(0, barCount) : tr;
    }

    Timer {
        running: root.scrollOn
        repeat: true
        interval: Math.max(8, Math.round(1000 / root.scrollSpeed))
        onTriggered: root.step()
    }
    onScrollOnChanged: { trail = []; levels = []; }
    onScrollDirChanged: trail = []

    readonly property bool glowOn: opt("glow", "enabled", true)
    readonly property real glowOpacity: opt("glow", "opacity", 0.9)
    readonly property real glowBlur: opt("glow", "blur", 1.0)
    readonly property int glowRadius: opt("glow", "radius", 48)

    readonly property int framerate: opt("cava", "framerate", 60)
    readonly property int noiseReduction: opt("cava", "noiseReduction", 77)
    readonly property string inputMethod: opt("cava", "input", "pipewire")
    readonly property string inputSource: opt("cava", "source", "auto")

    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t,
                       a.g + (b.g - a.g) * t,
                       a.b + (b.b - a.b) * t,
                       a.a + (b.a - a.a) * t);
    }
    function withAlpha(c, a) { return Qt.rgba(c.r, c.g, c.b, c.a * a); }
    function freqColor(i) { return mix(colorLow, colorHigh, barCount > 1 ? i / (barCount - 1) : 0); }

    property var levels: []
    property string lastLine: ""

    property var vals: []
    property var peaks: []
    property var peakHold: []
    property real pulse: 0
    property real bassAvg: 0
    property real lastBeat: 0
    property real silentMs: 0
    property bool present: true
    property bool dirty: true
    property bool peaksMoving: false
    property real lastTick: 0
    property var waveFill: []
    property var waveTop: []
    property var waveBottom: []
    property var peakTop: []
    property var peakBottom: []
    property var peakSegs: []

    onLevelsChanged: { dirty = true; detectBeat(); }

    function detectBeat() {
        if (!pulseOn) return;
        const lv = levels;
        if (!lv.length) return;
        let b;
        if (scrollOn) b = current;
        else {
            const k = Math.max(1, Math.round(lv.length * pulseBands));
            let s = 0;
            for (let i = 0; i < k; i++) s += lv[i] || 0;
            b = s / k;
        }
        const now = Date.now();
        bassAvg = bassAvg * 0.92 + b * 0.08;
        if (b >= pulseMin * 100 && b - bassAvg >= pulseJump && now - lastBeat >= pulseMinGap) {
            pulse = 1;
            lastBeat = now;
        }
    }

    function smoothLine(src, P, S) {
        const n = src.length;
        if (n < 2) return [];
        const pts = new Array(P);
        for (let j = 0; j < P; j++) {
            const a = Math.floor(j * n / P), b = Math.max(a + 1, Math.floor((j + 1) * n / P));
            let s = 0;
            for (let i = a; i < b; i++) s += src[i] || 0;
            pts[j] = s / (b - a);
        }
        const out = [];
        for (let j = 0; j < P - 1; j++) {
            const p0 = pts[Math.max(0, j - 1)], p1 = pts[j], p2 = pts[j + 1], p3 = pts[Math.min(P - 1, j + 2)];
            for (let s = 0; s < S; s++) {
                const t = s / S, t2 = t * t, t3 = t2 * t;
                out.push(Math.max(0, 0.5 * (2 * p1 + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2
                                           + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)));
            }
        }
        out.push(pts[P - 1]);
        return out;
    }

    function buildWave(v, pk) {
        const W = barsContent.width, Hh = barsContent.height;
        const base = bidirectional ? Hh / 2 : Hh;
        const line = smoothLine(v, Math.min(wavePoints, v.length), waveSmooth);
        const m = line.length;
        if (m < 2) { waveFill = []; waveTop = []; waveBottom = []; return; }
        const top = new Array(m), bot = new Array(m);
        for (let i = 0; i < m; i++) {
            const x = i / (m - 1) * W, h = Math.min(1, line[i]) * maxHeight;
            top[i] = Qt.point(x, base - h);
            bot[i] = Qt.point(x, base + h);
        }
        waveTop = top;
        waveBottom = bidirectional ? bot : [];
        waveFill = bidirectional ? top.concat(bot.slice().reverse())
                                 : top.concat([Qt.point(W, Hh), Qt.point(0, Hh)]);
        if (peaksOn && pk.length) {
            const pl = smoothLine(pk, Math.min(wavePoints, pk.length), waveSmooth);
            const pt = new Array(pl.length), pb = new Array(pl.length);
            for (let i = 0; i < pl.length; i++) {
                const x = i / (pl.length - 1) * W, h = Math.min(1, pl[i]) * maxHeight + peakGap + peakH / 2;
                pt[i] = Qt.point(x, base - h);
                pb[i] = Qt.point(x, base + h);
            }
            peakTop = pt;
            peakBottom = bidirectional ? pb : [];
        } else { peakTop = []; peakBottom = []; }
    }

    function buildCaps(pk) {
        const n = pk.length, W = barsContent.width, Hh = barsContent.height;
        const bw = Math.max(0, (W - spacing * (n - 1)) / n);
        const base = bidirectional ? Hh / 2 : Hh;
        const segs = [];
        for (let i = 0; i < n; i++) {
            if (pk[i] <= 0.01) continue;
            const x0 = i * (bw + spacing), x1 = x0 + bw;
            const d = pk[i] * maxHeight + peakGap + peakH / 2;
            segs.push([Qt.point(x0, base - d), Qt.point(x1, base - d)]);
            if (bidirectional) segs.push([Qt.point(x0, base + d), Qt.point(x1, base + d)]);
        }
        peakSegs = segs;
    }

    function frame() {
        const now = Date.now();
        const dt = lastTick ? Math.min(100, now - lastTick) : 16;
        lastTick = now;

        if (pulse > 0) { pulse = Math.max(0, pulse - dt / pulseDecay); dirty = true; }

        if (silenceOn) {
            let mx = 0;
            if (scrollOn) mx = current;
            else for (let i = 0; i < levels.length; i++) if (levels[i] > mx) mx = levels[i];
            silentMs = mx < silenceThr ? silentMs + dt : 0;
            present = silentMs < silenceDelay;
        } else present = true;

        if (!dirty && !peaksMoving && !(extraStyle && extra.moving)) return;
        const n = barCount, lv = levels, k = 1 + pulse * pulseScale;
        const v = new Array(n);
        const pk = peaks.length === n ? peaks.slice() : new Array(n).fill(0);
        const ph = peakHold.length === n ? peakHold : new Array(n).fill(0);
        let moving = false;
        for (let i = 0; i < n; i++) {
            v[i] = Math.max(0, Math.min(1, (lv[i] || 0) / 100 * gain * k));
            if (peaksOn) {
                if (v[i] >= pk[i]) { pk[i] = v[i]; ph[i] = now + peakHoldMs; }
                else if (now > ph[i]) pk[i] = Math.max(v[i], pk[i] - peakFall * dt / 1000);
                if (pk[i] > v[i] + 0.002) moving = true;
            }
        }
        vals = v;
        if (peaksOn) { peaks = pk; peakHold = ph; }
        if (waveStyle) buildWave(v, peaksOn ? pk : []);
        else if (peaksOn && capsStyle) buildCaps(pk);
        if (extraStyle) extra.build(v, dt);
        peaksMoving = moving;
        dirty = false;
    }

    Timer {
        running: root.visible
        repeat: true
        interval: (root.silenceOn && !root.present && root.shownLevel < 0.01) ? 200 : 16
        onTriggered: root.frame()
    }
    onStyleChanged: dirty = true
    onBarCountChanged: { peaks = []; peakHold = []; dirty = true; }

    readonly property string cavaConf:
        "[general]\n" +
        "bars = " + (scrollOn ? scrollBands : barCount) + "\n" +
        "framerate = " + framerate + "\n" +
        "[input]\n" +
        "method = " + inputMethod + "\n" +
        "source = " + inputSource + "\n" +
        "[smoothing]\n" +
        "noise_reduction = " + noiseReduction + "\n" +
        "[output]\n" +
        "method = raw\n" +
        "raw_target = /dev/stdout\n" +
        "data_format = ascii\n" +
        "ascii_max_range = 100\n" +
        "bar_delimiter = 59\n" +
        "frame_delimiter = 10\n"

    Process {
        id: cava
        running: true
        command: ["sh", "-c",
            'dir="${XDG_RUNTIME_DIR:-/tmp}"; f="$dir/cava_qs.conf"; ' +
            't=$(mktemp "$f.XXXXXX") || exit 1; printf "%s" "$1" > "$t" && mv -f "$t" "$f" || exit 1; ' +
            'exec cava -p "$f"',
            "sh", root.cavaConf]

        stdout: SplitParser {
            onRead: line => {
                if (line === root.lastLine) return;
                root.lastLine = line;
                const v = line.split(";").filter(s => s.length > 0).map(Number);
                if (v.length === 0) return;
                if (root.scrollOn) root.current = root.frameValue(v);
                else root.levels = v;
            }
        }

        onRunningChanged: if (!running) {
            restartTimer.interval = root.restartNow ? 300 : 3000;
            root.restartNow = false;
            restartTimer.restart();
        }
    }
    property bool restartNow: false
    Timer {
        id: restartTimer
        onTriggered: cava.running = true
    }
    onCavaConfChanged: if (cava.running) { restartNow = true; cava.running = false; }

    z: parallax.zOf(cfg)
    readonly property real depth: parallax.depthOf(cfg)
    transform: Translate { x: root.parallax.dx(root.depth); y: root.parallax.dy(root.depth) }

    x: circleStyle ? num("circle", "x", parent.width / 2) - width / 2
     : guitarStyle ? guitarL - guitarBleedL : -overflow
    y: circleStyle ? num("circle", "y", parent.height / 2) - height / 2
                   : parent.height - height + offsetY + (bidirectional ? maxHeight : 0)
    width: circleStyle ? circleSize
         : guitarStyle ? Math.max(50, parent.width - guitarL - guitarR + guitarBleedL + guitarBleedR)
         : parent.width + 2 * overflow
    height: circleStyle ? circleSize : (bidirectional ? maxHeight * 2 : maxHeight)

    property real shownLevel: (!silenceOn || present) ? 1 : 0
    Behavior on shownLevel { NumberAnimation { duration: root.silenceFade; easing.type: Easing.InOutQuad } }

    Item {
        id: vis
        anchors.fill: parent
        opacity: root.shownLevel
        visible: opacity > 0.001

        MultiEffect {
            visible: root.glowOn
            source: barsContent
            anchors.fill: barsContent
            z: -1
            blurEnabled: true
            blur: root.glowBlur
            blurMax: root.glowRadius
            brightness: 0.25 + root.pulse * root.pulseGlow * 0.5
            saturation: 0.5
            opacity: Math.min(1, root.glowOpacity * (1 + root.pulse * root.pulseGlow))
        }

        Item {
            id: barsContent
            anchors.fill: parent

            Repeater {
                model: root.style === "bars" ? root.barCount : 0

                Item {
                    id: barItem
                    required property int index
                    readonly property real bw: Math.max(0, (barsContent.width - root.spacing * (root.barCount - 1)) / root.barCount)
                    readonly property real val: root.vals[index] || 0
                    readonly property color fc: root.freqMode ? root.freqColor(index) : root.colorTop

                    x: index * (bw + root.spacing)
                    width: bw
                    height: barsContent.height

                    Rectangle {
                        width: parent.width
                        height: root.bidirectional
                            ? Math.max(4, barItem.val * root.maxHeight * 2)
                            : Math.max(3, barItem.val * root.maxHeight)
                        anchors.bottom: root.bidirectional ? undefined : parent.bottom
                        anchors.verticalCenter: root.bidirectional ? parent.verticalCenter : undefined
                        radius: Math.min(barItem.bw / 2, root.radiusMax)
                        opacity: root.barsOpacity

                        gradient: Gradient {
                            GradientStop {
                                position: 0.0
                                color: root.freqMode
                                    ? root.withAlpha(barItem.fc, root.edgeOpacity)
                                    : (root.bidirectional ? root.colorBottom : root.mix(root.colorBottom, root.colorTop, barItem.val))
                            }
                            GradientStop {
                                position: 0.5
                                color: root.freqMode
                                    ? root.withAlpha(barItem.fc, root.bidirectional ? root.centerOpacity : (root.edgeOpacity + root.centerOpacity) / 2)
                                    : (root.bidirectional ? root.mix(root.colorBottom, root.colorTop, barItem.val)
                                                          : root.mix(root.colorBottom, root.colorTop, barItem.val * 0.5))
                            }
                            GradientStop {
                                position: 1.0
                                color: root.freqMode
                                    ? root.withAlpha(barItem.fc, root.bidirectional ? root.edgeOpacity : root.centerOpacity)
                                    : root.colorBottom
                            }
                        }

                        Behavior on height { enabled: !root.scrollOn && root.barAnimMs > 0; NumberAnimation { duration: root.barAnimMs } }
                    }
                }
            }

            Shape {
                id: caps
                visible: root.peaksOn && root.capsStyle
                anchors.fill: parent
                opacity: root.peakOpacity
                ShapePath {
                    fillColor: "transparent"
                    strokeWidth: root.peakH
                    capStyle: ShapePath.FlatCap
                    strokeColor: root.peakColorStr.length ? root.peakColorStr : root.colorTop
                    strokeGradient: (root.peakColorStr.length || !root.freqMode) ? null : capGrad
                    PathMultiline { paths: root.peakSegs }
                }
                LinearGradient {
                    id: capGrad
                    x1: 0; y1: 0; x2: caps.width; y2: 0
                    GradientStop { position: 0; color: root.colorLow }
                    GradientStop { position: 1; color: root.colorHigh }
                }
            }

            VisStyles {
                id: extra
                viz: root
                anchors.fill: parent
                visible: root.extraStyle
            }

            Shape {
                id: wave
                visible: root.waveStyle
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                opacity: root.barsOpacity

                ShapePath {
                    strokeWidth: -1
                    strokeColor: "transparent"
                    fillGradient: LinearGradient {
                        x1: 0; y1: root.freqMode ? 0 : (root.bidirectional ? wave.height / 2 - root.maxHeight : 0)
                        x2: root.freqMode ? wave.width : 0
                        y2: root.freqMode ? 0 : (root.bidirectional ? wave.height / 2 : wave.height)
                        GradientStop { position: 0; color: root.withAlpha(root.freqMode ? root.colorLow : root.colorTop, root.waveFillOpacity) }
                        GradientStop { position: 1; color: root.withAlpha(root.freqMode ? root.colorHigh : root.colorBottom, root.waveFillOpacity * (root.freqMode ? 1 : root.centerOpacity)) }
                    }
                    PathPolyline { path: root.waveFill }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeWidth: root.waveLineWidth
                    joinStyle: ShapePath.RoundJoin
                    capStyle: ShapePath.RoundCap
                    strokeGradient: LinearGradient {
                        x1: 0; y1: 0; x2: wave.width; y2: 0
                        GradientStop { position: 0; color: root.withAlpha(root.freqMode ? root.colorLow : root.colorTop, root.waveLineOpacity) }
                        GradientStop { position: 1; color: root.withAlpha(root.freqMode ? root.colorHigh : root.colorTop, root.waveLineOpacity) }
                    }
                    PathPolyline { path: root.waveTop }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeWidth: root.bidirectional ? root.waveLineWidth : 0
                    joinStyle: ShapePath.RoundJoin
                    capStyle: ShapePath.RoundCap
                    strokeGradient: LinearGradient {
                        x1: 0; y1: 0; x2: wave.width; y2: 0
                        GradientStop { position: 0; color: root.withAlpha(root.freqMode ? root.colorLow : root.colorTop, root.waveLineOpacity) }
                        GradientStop { position: 1; color: root.withAlpha(root.freqMode ? root.colorHigh : root.colorTop, root.waveLineOpacity) }
                    }
                    PathPolyline { path: root.waveBottom }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeWidth: root.peaksOn ? root.peakH : 0
                    capStyle: ShapePath.RoundCap
                    strokeColor: root.withAlpha(root.peakColorStr.length ? Qt.color(root.peakColorStr) : root.mix(root.colorLow, root.colorHigh, 0.5), root.peakOpacity)
                    PathPolyline { path: root.peakTop }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeWidth: root.peaksOn && root.bidirectional ? root.peakH : 0
                    capStyle: ShapePath.RoundCap
                    strokeColor: root.withAlpha(root.peakColorStr.length ? Qt.color(root.peakColorStr) : root.mix(root.colorLow, root.colorHigh, 0.5), root.peakOpacity)
                    PathPolyline { path: root.peakBottom }
                }
            }
        }
    }
}
