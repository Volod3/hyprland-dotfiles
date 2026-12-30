import QtQuick

// Світлодіодне табло 72×13 (Nothing). Клік — далі: годинник → рядок, що біжить → «понг» (ракетка йде за курсором).
Item {
    id: l
    property bool live: true
    property string line: ""               // текст рядка, що біжить
    property int pct: -1
    property bool hot: false
    property point at: Qt.point(0, 0)
    signal score()
    readonly property int cols: 72
    readonly property int rows: 13
    readonly property real pitch: width / cols
    height: Math.round(pitch * rows)
    property int mode: 0
    function next() { mode = (mode + 1) % 3 }

    readonly property var font5: ({ "0": "3E5149453E", "1": "00427F4000", "2": "4261514946", "3": "2141454B31", "4": "1814127F10", "5": "2745454539", "6": "3C4A494930", "7": "0171090503", "8": "3649494936", "9": "064949291E",
        "A": "7E1111117E", "B": "7F49494936", "C": "3E41414122", "D": "7F4141221C", "E": "7F49494941", "F": "7F09090901", "G": "3E4149497A", "H": "7F0808087F", "I": "00417F4100", "J": "2040413F01", "K": "7F08142241", "L": "7F40404040", "M": "7F020C027F",
        "N": "7F0408107F", "O": "3E4141413E", "P": "7F09090906", "Q": "3E4151215E", "R": "7F09192946", "S": "4649494931", "T": "01017F0101", "U": "3F4040403F", "V": "1F2040201F", "W": "3F4038403F", "X": "6314081463", "Y": "0708700807", "Z": "6151494543",
        "А": "7E1111117E", "Б": "7F49494931", "В": "7F49494936", "Г": "7F01010101", "Ґ": "7E02020203", "Д": "603E213F60", "Е": "7F49494941", "Є": "3E49494122", "Ж": "77087F0877", "З": "2241494936", "И": "7F1008047F", "І": "00417F4100", "Ї": "00457C4500", "Й": "7C2112097C",
        "К": "7F08142241", "Л": "407E01017F", "М": "7F020C027F", "Н": "7F0808087F", "О": "3E4141413E", "П": "7F0101017F", "Р": "7F09090906", "С": "3E41414122", "Т": "01017F0101", "У": "474848483F", "Ф": "0E117F110E", "Х": "6314081463", "Ц": "3F20203F60", "Ч": "070808087F",
        "Ш": "7F407C407F", "Щ": "3F203F2070", "Ь": "7F48484830", "Ю": "7F083E413E", "Я": "462919097F", "Ы": "7F4830007F", "Э": "2241494A3C", "Ъ": "017F484830", "Ё": "7C55545544", ".": "0060600000", ",": "0050300000", ":": "0036360000", "%": "2313086462", "-": "0808080808", "!": "00005F0000", "'": "0000030000", "’": "0000030000", "/": "2010080402", "+": "08083E0808", "·": "0018180000" })
    function spell(c, s, x, y, k) {        // намалювати рядок; повертає, де закінчився
        c.fillStyle = k || "#f4f4f4"
        for (const ch of String(s).toUpperCase()) {
            const h = font5[ch]; if (!h) { x += 4; continue }
            let used = false
            for (let i = 0; i < 5; i++) { const b = parseInt(h.substr(i * 2, 2), 16); if (b) used = true; for (let j = 0; j < 7; j++) if (b >> j & 1) c.fillRect(x + i, y + j, 1, 1) }
            x += used ? 6 : 4
        }
        return x
    }
    property int stripW: 72
    property real off: 0                    // зсув у діодах; дробовий — діоди перетікають
    Timer { running: l.live && l.visible && l.mode === 0; interval: 1000; repeat: true; triggeredOnStart: true; onTriggered: cv.requestPaint() }
    onModeChanged: { off = mode === 1 ? -cols : 0; cv.requestPaint(); reset() }
    onLineChanged: cv.requestPaint()
    onPctChanged: cv.requestPaint()

    // ── понг: табло проти тебе ──
    property real bx: 36; property real by: 6; property real vx: 26; property real vy: 9; property real me: 6; property real it_: 6; property int a: 0; property int b: 0
    function reset() { bx = 36; by = 6; vx = (Math.random() < 0.5 ? -1 : 1) * 26; vy = (Math.random() - 0.5) * 18 }
    function pong(dt) {
        bx += vx * dt; by += vy * dt
        if (by < 0) { by = -by; vy = Math.abs(vy) } if (by > 12) { by = 24 - by; vy = -Math.abs(vy) }
        const want = hot ? at.y / pitch : by; me += (want - me) * Math.min(1, dt * 14); it_ += (by - it_) * Math.min(1, dt * (vx > 0 ? 3.4 : 1.2))
        if (bx < 2 && vx < 0) { if (Math.abs(by - me) < 2.6) { vx = Math.min(58, -vx * 1.06); vy += (by - me) * 5 } else if (bx < -1) { b = (b + 1) % 10; reset() } }
        if (bx > 69 && vx > 0) { if (Math.abs(by - it_) < 2.4) { vx = -vx; vy += (by - it_) * 5 } else if (bx > 73) { a = (a + 1) % 10; score(); reset() } }
        cv.requestPaint()
    }
    FrameAnimation { running: l.live && l.visible && l.mode > 0
        onTriggered: { const dt = Math.min(0.05, frameTime); if (l.mode === 1) { l.off += dt * 27; if (l.off > l.stripW) l.off = -l.cols } else l.pong(dt) } }

    Canvas {
        id: cv
        width: 640; height: l.rows; renderTarget: Canvas.Image; renderStrategy: Canvas.Immediate
        onPaint: {
            const c = getContext("2d"); c.fillStyle = "#000000"; c.fillRect(0, 0, width, height)
            if (l.mode === 0) {
                const d = new Date(), z = n => String(n).padStart(2, "0"); let x = l.spell(c, z(d.getHours()), 1, 2)
                if (d.getSeconds() % 2 === 0) { c.fillStyle = "#d71921"; c.fillRect(x, 4, 1, 1); c.fillRect(x, 6, 1, 1) }
                l.spell(c, z(d.getMinutes()), x + 2, 2)
                l.spell(c, z(d.getDate()) + "." + z(d.getMonth() + 1), 43, 2, "#8a8a8a")
                for (let i = 0; i < 30; i++) { c.fillStyle = i <= d.getSeconds() / 2 ? "#f4f4f4" : "#2c2c2c"; c.fillRect(1 + i, 11, 1, 1) }
                if (l.pct >= 0) for (let i = 0; i < 29; i++) { c.fillStyle = i < l.pct / 100 * 29 ? (l.pct < 20 ? "#d71921" : "#8a8a8a") : "#2c2c2c"; c.fillRect(42 + i, 11, 1, 1) }
            } else if (l.mode === 1) {
                l.stripW = Math.min(width, l.spell(c, l.line, 0, 3)); c.fillStyle = "#d71921"; c.fillRect(Math.min(width - 2, l.stripW + 1), 5, 2, 2); l.stripW += 4
            } else {
                c.fillStyle = "#3a3a3a"; for (let y = 0; y < 13; y += 2) c.fillRect(36, y, 1, 1)
                l.spell(c, l.a, 27, 3, "#3d3d3d"); l.spell(c, l.b, 41, 3, "#3d3d3d")
                const dot = (x, y, m) => { const X = Math.floor(x), Y = Math.floor(y); for (const [i, j] of [[0, 0], [1, 0], [0, 1], [1, 1]]) { const k = (i ? x - X : 1 - x + X) * (j ? y - Y : 1 - y + Y); if (k > 0.03) { c.globalAlpha = k; c.fillStyle = m; c.fillRect(X + i, Y + j, 1, 1) } } c.globalAlpha = 1 }
                for (let i = -2; i <= 2; i++) { dot(1, l.me + i, "#f4f4f4"); dot(70, l.it_ + i, "#8a8a8a") } dot(l.bx, l.by, "#ff2a33")
            }
        }
    }
    ShaderEffectSource { id: ses; sourceItem: cv; hideSource: true; smooth: false; textureSize: Qt.size(640, l.rows); visible: false }
    ShaderEffect {
        anchors.fill: parent
        property variant src: ses
        property vector2d grid: Qt.vector2d(l.cols, l.rows)
        property vector2d tex: Qt.vector2d(640, l.rows)
        property real off: l.off
        property real hov: l.hot ? 1 : 0
        property vector2d mouse: Qt.vector2d(l.at.x / l.pitch, l.at.y / l.pitch)
        property color mark: "#d71921"
        Behavior on hov { NumberAnimation { duration: 240 } }
        fragmentShader: Qt.resolvedUrl("led.frag.qsb")
    }
}
