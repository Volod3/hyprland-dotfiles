import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts

// ZaZe0_NotO
// yes, it's always the browser
PanelWindow {
    id: win

    property bool open: false
    property real closedAt: 0
    property var cfg: ({})
    property var d: ({})
    property string procTab: "cpu"

    property var hCpu: []
    property var hMem: []
    property var hTemp: []
    property var hWatts: []
    property var hNet: []
    readonly property real intervalSec: Math.max(0.5, Number(get("update.intervalSec", 2)))
    readonly property real histStep: Math.max(1, Number(get("history.stepSec", 5)))
    readonly property real histSec: Math.max(60, Number(get("history.seconds", 600)))
    readonly property int histLen: Math.max(10, Math.round(histSec / histStep))
    property bool histMissing: false

    function parseHistory(txt) {
        const rows = String(txt || "").split("\n")
        const now = Date.now() / 1000
        const c = [], m = [], tp = [], w = [], n = []
        for (let i = 0; i < rows.length; i++) {
            const f = rows[i].split("\t")
            if (f.length < 6) continue
            const ts = Number(f[0])
            if (!(ts > 0) || now - ts > histSec + histStep) continue
            c.push(Number(f[1]) || 0); m.push(Number(f[2]) || 0); tp.push(Number(f[3]) || 0)
            w.push(Number(f[4]) || 0); n.push(Number(f[5]) || 0)
        }
        const k = histLen
        hCpu = c.slice(-k); hMem = m.slice(-k); hTemp = tp.slice(-k); hWatts = w.slice(-k); hNet = n.slice(-k)
    }

    FileView {
        id: histFile
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/sysmon-history.tsv"
        printErrors: false
        onLoaded: { win.histMissing = false; win.parseHistory(text()) }
        onLoadFailed: win.histMissing = true
    }
    Timer {
        interval: win.histStep * 1000
        repeat: true
        running: win.open
        triggeredOnStart: true
        onTriggered: histFile.reload()
    }

    function toggle() {
        if (!open && Date.now() - closedAt < 400) return
        open = !open
    }
    onOpenChanged: {
        if (!open) closedAt = Date.now()
        else d = ({})
        sampler.running = open
    }

    function stripJsonc(src) {
        let out = "", i = 0, inStr = false
        const n = src.length
        while (i < n) {
            const c = src[i], nx = src[i + 1]
            if (inStr) {
                out += c
                if (c === "\\") { out += nx || ""; i += 2; continue }
                if (c === "\"") inStr = false
                i++; continue
            }
            if (c === "\"") { inStr = true; out += c; i++; continue }
            if (c === "/" && nx === "/") { while (i < n && src[i] !== "\n") i++; continue }
            if (c === "/" && nx === "*") { const e = src.indexOf("*/", i + 2); i = e < 0 ? n : e + 2; continue }
            out += c; i++
        }
        let res = ""
        inStr = false
        for (let j = 0; j < out.length; j++) {
            const c = out[j]
            if (inStr) {
                res += c
                if (c === "\\") { res += out[j + 1] || ""; j++; continue }
                if (c === "\"") inStr = false
                continue
            }
            if (c === "\"") { inStr = true; res += c; continue }
            if (c === ",") {
                let k = j + 1
                while (k < out.length && /\s/.test(out[k])) k++
                if (out[k] === "}" || out[k] === "]") continue
            }
            res += c
        }
        return res
    }

    FileView {
        id: cfgFile
        path: Quickshell.shellPath("sysmon.json")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                win.cfg = JSON.parse(win.stripJsonc(text()))
            } catch (e) {
                console.warn("[sysmon] sysmon.json: " + e)
            }
        }
    }

    function isList(v) { return !!v && typeof v !== "string" && typeof v.length === "number" }
    function list(v) { return isList(v) ? Array.prototype.slice.call(v) : [] }
    function obj(v) { return (v && typeof v === "object" && !isList(v)) ? v : ({}) }
    function get(path, def) {
        let o = cfg
        const parts = String(path).split(".")
        for (let i = 0; i < parts.length; i++) {
            if (!o || typeof o !== "object") return def
            o = o[parts[i]]
        }
        return (o === undefined || o === null) ? def : o
    }
    function col(v, def) {
        const s = String(v === undefined || v === null ? def : v)
        const pal = obj(cfg.colors)
        if (pal[s] !== undefined) return pal[s]
        if (defaults[s] !== undefined) return defaults[s]
        return s
    }
    function qc(c) { return typeof c === "string" ? Qt.color(c) : c }
    function alpha(c, a) { const q = qc(c); return Qt.rgba(q.r, q.g, q.b, q.a * a) }
    function css(c, a) {
        const q = qc(c)
        return "rgba(" + Math.round(q.r * 255) + "," + Math.round(q.g * 255) + "," + Math.round(q.b * 255) + ","
            + (q.a * (a === undefined ? 1 : a)).toFixed(3) + ")"
    }

    readonly property var defaults: ({
        background: "#1a233a", card: "#262f48", accent: "#d982b5", accent2: "#9fc4f0",
        onAccent: "#1f182e", text: "#f0e6f6", subtext: "#a3abc6", border: "#b39ddb",
        track: "#14ffffff", warn: "#f5c28b", crit: "#f38ba8"
    })
    readonly property color cBg: col("background")
    readonly property color cCard: col("card")
    readonly property color cAccent: col("accent")
    readonly property color cAccent2: col("accent2")
    readonly property color cOnAccent: col("onAccent")
    readonly property color cText: col("text")
    readonly property color cSub: col("subtext")
    readonly property color cTrack: col("track")
    readonly property color cWarn: col("warn")
    readonly property color cCrit: col("crit")

    readonly property string iconFont: get("fonts.icon", "JetBrainsMono Nerd Font")
    readonly property string textFont: get("fonts.text", "")
    readonly property string numFont: get("fonts.numbers", "") || textFont
    function fs(key, def) { return Math.round(Number(get("fonts.sizes." + key, def))) }

    readonly property var icons: ({
        chart: 0xF0128, terminal: 0xF018D, monitor: 0xF0379, settings: 0xF0493,
        sleep: 0xF04B2, bolt: 0xF0241, plug: 0xF06A5, fan: 0xF0210, power: 0xF0425
    })
    function ic(name) {
        const s = String(name || "")
        return icons[s] !== undefined ? String.fromCodePoint(icons[s]) : s
    }

    function run(cmd) {
        if (typeof cmd === "string") Quickshell.execDetached(["sh", "-c", cmd])
        else if (list(cmd).length) Quickshell.execDetached(list(cmd).map(String))
    }
    function title(key, def) { return String(get("titles." + key, def)) }
    function hint(key, def) { return get("hints.show", true) === false ? "" : String(get("hints." + key, def)) }

    function none() { return get("labels.none", "—") }
    function has(v) { return v !== null && v !== undefined && !isNaN(Number(v)) }
    function gb(b) { return has(b) ? (Number(b) / 1073741824).toFixed(1) : none() }
    function bytes(b) {
        if (!has(b)) return none()
        b = Number(b)
        if (b >= 1073741824) return (b / 1073741824).toFixed(1) + " GB"
        if (b >= 1048576) return Math.round(b / 1048576) + " MB"
        return Math.round(b / 1024) + " KB"
    }
    function speed(b) {
        if (!has(b)) return none()
        b = Math.max(0, Number(b))
        if (b >= 1048576) return (b / 1048576).toFixed(1) + " MB/s"
        if (b >= 1024) return Math.round(b / 1024) + " KB/s"
        return Math.round(b) + " B/s"
    }
    function duration(m) {
        m = Number(m)
        if (!(m > 0)) return ""
        const h = Math.floor(m / 60)
        return (h > 0 ? h + " h " : "") + (m % 60) + " min"
    }
    function lvl(v, warn, crit, base) {
        if (has(v) && v >= crit) return cCrit
        if (has(v) && v >= warn) return cWarn
        return base === undefined ? cText : base
    }

    Process {
        id: sampler
        command: ["bash", Quickshell.shellPath("sysmon.sh")]
        environment: ({
            SYSMON_INTERVAL: String(win.intervalSec),
            SYSMON_TOP: String(win.get("procs.count", 6)),
            SYSMON_NVSMI: win.get("update.nvidiaSmi", true) ? "1" : "0",
            SYSMON_DISK: String(win.get("sensors.disk", "/")),
            SYSMON_TEMP: String(win.get("sensors.cpuTemp", "/sys/devices/platform/coretemp.0/hwmon/hwmon*/temp1_input"))
        })
        stdout: SplitParser {
            onRead: line => {
                let x
                try { x = JSON.parse(line) } catch (e) { return }
                win.d = x
            }
        }
        stderr: SplitParser { onRead: line => console.warn("[sysmon] " + line) }
        onRunningChanged: if (!running && win.open) restart.start()
    }
    Timer {
        id: restart
        interval: 1500
        onTriggered: if (win.open) sampler.running = true
    }

    property real shown: open ? 1 : 0
    Behavior on shown { NumberAnimation { duration: win.get("panel.animMs", 180); easing.type: Easing.OutCubic } }
    visible: shown > 0.001

    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "sysmon"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0

    readonly property bool onLeft: get("panel.edge", "right") === "left"
    anchors {
        top: true
        right: !win.onLeft
        left: win.onLeft
    }
    margins {
        top: win.get("panel.marginTop", 8)
        right: win.get("panel.marginRight", 10)
        left: win.get("panel.marginLeft", 10)
    }
    implicitWidth: get("panel.width", 420)
    implicitHeight: card.implicitHeight

    HyprlandFocusGrab {
        windows: [win]
        active: win.open && win.visible
        onCleared: win.open = false
    }

    component Spark: Canvas {
        id: sp
        property var values: []
        property real maxV: 0
        property color color: win.cAccent
        Layout.fillWidth: true
        implicitHeight: 32
        onValuesChanged: requestPaint()
        onColorChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const v = sp.values || []
            if (v.length < 2 || width <= 0) return
            let mx = sp.maxV
            if (!(mx > 0)) {
                mx = 0
                for (let i = 0; i < v.length; i++) mx = Math.max(mx, v[i])
                mx = mx > 0 ? mx * 1.15 : 1
            }
            const step = width / Math.max(1, win.histLen - 1)
            const x0 = width - (v.length - 1) * step
            const y = val => height - 1 - Math.min(1, Math.max(0, val / mx)) * (height - 3)

            ctx.beginPath()
            ctx.moveTo(x0, height)
            for (let i = 0; i < v.length; i++) ctx.lineTo(x0 + i * step, y(v[i]))
            ctx.lineTo(x0 + (v.length - 1) * step, height)
            ctx.closePath()
            const g = ctx.createLinearGradient(0, 0, 0, height)
            g.addColorStop(0, win.css(sp.color, 0.35))
            g.addColorStop(1, win.css(sp.color, 0.02))
            ctx.fillStyle = g
            ctx.fill()

            ctx.beginPath()
            for (let i = 0; i < v.length; i++) {
                const px = x0 + i * step, py = y(v[i])
                if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py)
            }
            ctx.lineWidth = 1.5
            ctx.lineJoin = "round"
            ctx.strokeStyle = win.css(sp.color)
            ctx.stroke()
        }
    }

    component SecTitle: Text {
        color: win.cSub
        font.family: win.textFont
        font.pixelSize: win.fs("section", 11)
        font.bold: true
        font.letterSpacing: 1.2
        font.capitalization: Font.AllUppercase
    }
    component Lbl: Text {
        color: win.cText
        font.family: win.textFont
        font.pixelSize: win.fs("label", 13)
        elide: Text.ElideRight
    }
    component Num: Text {
        color: win.cText
        font.family: win.numFont
        font.pixelSize: win.fs("label", 13)
        font.bold: true
    }
    component Small: Text {
        color: win.cSub
        font.family: win.textFont
        font.pixelSize: win.fs("small", 12)
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }
    component KV: RowLayout {
        property string k: ""
        property string v: ""
        property color vColor: win.cText
        Layout.fillWidth: true
        spacing: 8
        Lbl { text: parent.k; Layout.fillWidth: true }
        Num { text: parent.v; color: parent.vColor }
    }

    component Border: Canvas {
        readonly property var b: win.obj(win.get("panel.border", null))
        readonly property real bw: win.has(b.width) ? Number(b.width) : 2
        readonly property real rad: win.has(b.radius) ? Number(b.radius) : 22
        readonly property color c1: win.col(b.color, "#d982b5")
        readonly property color c2: b.color2 === "" ? c1 : win.col(b.color2, "#b39ddb")
        readonly property real op: win.has(b.opacity) ? Number(b.opacity) : 0.85
        readonly property int glow: Math.round(win.has(b.glow) ? Number(b.glow) : 12)
        readonly property color glowCol: win.col(b.glowColor, "#b39ddb")
        readonly property real gop: win.has(b.glowOpacity) ? Number(b.glowOpacity) : 0.35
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
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            if (width <= 0 || height <= 0) return
            ctx.lineWidth = 1
            for (let i = 0; i < glow; i++) {
                const k = 1 - i / glow, o = bw + i + 0.5
                ctx.strokeStyle = win.css(glowCol, gop * k * k)
                rr(ctx, o, o, width - 2 * o, height - 2 * o, Math.max(0, rad - o))
                ctx.stroke()
            }
            if (bw > 0) {
                const a = (win.has(b.angle) ? Number(b.angle) : 90) * Math.PI / 180
                const cx = width / 2, cy = height / 2
                const len = (Math.abs(width * Math.cos(a)) + Math.abs(height * Math.sin(a))) / 2
                const g = ctx.createLinearGradient(cx - Math.cos(a) * len, cy - Math.sin(a) * len,
                                                   cx + Math.cos(a) * len, cy + Math.sin(a) * len)
                g.addColorStop(0, win.css(c1, op))
                g.addColorStop(1, win.css(c2, op))
                ctx.lineWidth = bw
                ctx.strokeStyle = g
                rr(ctx, bw / 2, bw / 2, width - bw, height - bw, Math.max(0, rad - bw / 2))
                ctx.stroke()
            }
        }
        onBChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }

    component Card: Rectangle {
        default property alias content: inner.data
        Layout.fillWidth: true
        implicitHeight: inner.implicitHeight + 20
        radius: 12
        color: win.alpha(win.cCard, 0.85)
        ColumnLayout {
            id: inner
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10; leftMargin: 12; rightMargin: 12 }
            spacing: 3
        }
    }

    readonly property var sections: {
        const s = list(get("sections", null))
        return s.length ? s.map(String) : ["header", "graphs", "procs", "gpu", "energy", "io"]
    }
    function sectionComp(name) {
        switch (name) {
        case "header": return secHeader
        case "graphs": return secGraphs
        case "procs": return secProcs
        case "gpu": return secGpu
        case "energy": return secEnergy
        case "io": return secIo
        }
        return null
    }

    Component {
        id: secHeader
        RowLayout {
            spacing: 8
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                    text: win.get("header.title", "System")
                    color: win.cText
                    font.family: win.textFont
                    font.pixelSize: win.fs("title", 17)
                    font.bold: true
                }
                Small {
                    text: [win.d.cpuModel, win.d.kernel ? "Linux " + win.d.kernel : ""].filter(s => !!s).join(" · ")
                          || win.get("labels.loading", "collecting data…")
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                }
            }
            Repeater {
                model: {
                    const b = win.list(win.get("header.buttons", null))
                    return b.length ? b : [{ icon: "chart", cmd: "kitty -e htop" }]
                }
                delegate: Rectangle {
                    required property var modelData
                    implicitWidth: 32
                    implicitHeight: 32
                    radius: 16
                    color: hb.containsMouse ? win.alpha(win.cText, 0.1) : "transparent"
                    border.width: 1
                    border.color: win.alpha(win.cText, 0.14)
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Text {
                        anchors.centerIn: parent
                        text: win.ic(parent.modelData.icon)
                        color: win.cText
                        font.family: win.iconFont
                        font.pixelSize: win.fs("icon", 16)
                    }
                    MouseArea {
                        id: hb
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (parent.modelData.close !== false) win.open = false
                            win.run(parent.modelData.cmd)
                        }
                    }
                }
            }
        }
    }

    Component {
        id: secGraphs
        ColumnLayout {
            spacing: 6
            SecTitle {
                text: win.title("graphs", "Last {m} min").replace("{m}", Math.round(win.histSec / 60))
            }

            Small {
                visible: win.histMissing
                text: "no history, sysmon-history.sh is not running"
                color: win.cWarn
            }
            KV {
                k: "CPU"
                v: win.has(win.d.cpu) ? Math.round(win.d.cpu) + "%" : win.none()
                vColor: win.lvl(win.d.cpu, 80, 95)
            }
            Spark { values: win.hCpu; maxV: 100; color: win.cAccent2 }
            Row {
                id: coresRow
                readonly property var cores: win.list(win.d.cores)
                Layout.fillWidth: true
                readonly property int barH: 18
                readonly property bool showPct: win.get("cores.showPercent", true) !== false
                Layout.preferredHeight: barH + (showPct ? 14 : 0)
                height: barH + (showPct ? 14 : 0)
                spacing: 3
                visible: cores.length > 0
                Repeater {
                    model: coresRow.cores.length
                    delegate: Item {
                        id: coreCell
                        required property int index
                        readonly property real v: Number(coresRow.cores[index]) || 0
                        width: (coresRow.width - (coresRow.cores.length - 1) * coresRow.spacing) / Math.max(1, coresRow.cores.length)
                        height: coresRow.height
                        Rectangle {
                            width: parent.width
                            height: coresRow.barH
                            radius: 3
                            color: win.cTrack
                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: Math.max(2, parent.height * Math.min(1, coreCell.v / 100))
                                radius: 3
                                color: win.lvl(coreCell.v, 80, 95, win.cAccent2)
                                Behavior on height { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                            }
                        }
                        Text {
                            visible: coresRow.showPct
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Math.round(coreCell.v) + win.get("cores.suffix", "%")
                            color: win.lvl(coreCell.v, 80, 95, win.cSub)
                            font.family: win.numFont
                            font.pixelSize: win.fs("cores", 10)
                        }
                    }
                }
            }
            Small { text: win.hint("cores", "one bar is one core"); visible: text.length > 0; font.pixelSize: win.fs("small", 12) - 1; opacity: 0.8 }

            Item { implicitHeight: 4 }
            KV {
                k: "Memory"
                v: win.d.memT ? win.gb(win.d.memU) + " / " + win.gb(win.d.memT) + " GB" : win.none()
                vColor: win.lvl(win.d.memT ? win.d.memU / win.d.memT * 100 : null, 85, 95)
            }
            Spark { values: win.hMem; maxV: 100; color: win.cAccent }
            Small {
                visible: win.d.swapT > 0
                text: "swap: " + win.gb(win.d.swapU) + " / " + win.gb(win.d.swapT) + " GB"
            }

            Item { implicitHeight: 4 }
            KV {
                k: "Temperature"
                v: (win.has(win.d.temp) ? "CPU " + win.d.temp + "°" : "") + (win.has(win.d.nvmeTemp) ? " · NVMe " + win.d.nvmeTemp + "°" : "")
                vColor: win.lvl(win.d.temp, 75, 90)
            }
            Spark { values: win.hTemp; maxV: 100; color: win.cWarn }
        }
    }

    Component {
        id: secProcs
        ColumnLayout {
            spacing: 3
            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: 4
                SecTitle { text: win.title("procs", "Who is eating it"); Layout.fillWidth: true }
                Repeater {
                    model: [{ k: "cpu", t: "CPU" }, { k: "mem", t: "Memory" }]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool sel: win.procTab === modelData.k
                        implicitWidth: tabTxt.implicitWidth + 20
                        implicitHeight: 24
                        radius: 12
                        color: sel ? win.cAccent : (tm.containsMouse ? win.alpha(win.cText, 0.12) : win.alpha(win.cText, 0.05))
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Text {
                            id: tabTxt
                            anchors.centerIn: parent
                            text: parent.modelData.t
                            color: parent.sel ? win.cOnAccent : win.cText
                            font.family: win.textFont
                            font.pixelSize: win.fs("small", 12)
                            font.bold: parent.sel
                        }
                        MouseArea {
                            id: tm
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.procTab = parent.modelData.k
                        }
                    }
                }
            }
            Repeater {
                model: win.list(win.procTab === "cpu" ? win.d.pc : win.d.pm)
                delegate: Item {
                    id: pr
                    required property var modelData
                    readonly property bool byCpu: win.procTab === "cpu"
                    readonly property bool hot: byCpu ? modelData.c >= win.get("procs.warn", 40)
                                                      : (win.d.memT ? modelData.m / win.d.memT * 100 >= 25 : false)
                    readonly property real frac: byCpu ? Math.min(1, modelData.c / 100)
                                                       : (win.d.memT ? Math.min(1, modelData.m / win.d.memT * 4) : 0)
                    Layout.fillWidth: true
                    implicitHeight: 28
                    Rectangle {
                        anchors.fill: parent
                        radius: 8
                        color: win.alpha(win.cText, 0.035)
                        clip: true
                        Rectangle {
                            height: parent.height
                            width: parent.width * pr.frac
                            radius: 8
                            color: win.alpha(pr.hot ? win.cCrit : win.cAccent, pr.hot ? 0.24 : 0.18)
                        }
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8
                        Lbl { text: pr.modelData.n; Layout.fillWidth: true }
                        Text {
                            text: pr.byCpu ? (pr.modelData.m > 0 ? win.bytes(pr.modelData.m) : "") : Number(pr.modelData.c).toFixed(1) + "%"
                            color: win.cSub
                            font.family: win.numFont
                            font.pixelSize: win.fs("small", 12)
                        }
                        Num {
                            Layout.preferredWidth: 62
                            horizontalAlignment: Text.AlignRight
                            text: pr.byCpu ? Number(pr.modelData.c).toFixed(1) + "%" : win.bytes(pr.modelData.m)
                            color: pr.hot ? win.cCrit : win.cText
                        }
                    }
                }
            }
            Small {
                text: win.procTab === "cpu" ? win.hint("procsCpu", "% of one core like in htop, all processes of an app are one row")
                                            : win.hint("procsMem", "memory is approximate, shared parts are counted more than once")
                visible: text.length > 0
                font.pixelSize: win.fs("small", 12) - 1
                opacity: 0.8
                Layout.topMargin: 2
            }
        }
    }

    Component {
        id: secGpu
        ColumnLayout {
            spacing: 6
            SecTitle { text: win.title("gpu", "Graphics cards") }
            Card {
                id: nvCard
                readonly property var g: win.d.nv || ({})
                readonly property bool awake: g.state === "active"
                readonly property var holders: win.list(g.holders)
                visible: !!win.d.nv
                RowLayout {
                    Layout.fillWidth: true
                    Lbl { text: nvCard.g.name || "NVIDIA"; font.bold: true; Layout.fillWidth: true }
                    Rectangle {
                        implicitWidth: stTxt.implicitWidth + 16
                        implicitHeight: 20
                        radius: 10
                        color: nvCard.awake ? win.alpha(win.cWarn, 0.2) : win.alpha(win.cText, 0.08)
                        Text {
                            id: stTxt
                            anchors.centerIn: parent
                            text: nvCard.awake ? "awake" : win.ic("sleep") + " asleep"
                            color: nvCard.awake ? win.cWarn : win.cSub
                            font.family: win.iconFont
                            font.pixelSize: win.fs("small", 12) - 1
                        }
                    }
                }
                Small {
                    visible: nvCard.awake
                    text: [win.has(nvCard.g.util) ? nvCard.g.util + "%" : "",
                           win.has(nvCard.g.temp) ? nvCard.g.temp + "°" : "",
                           win.has(nvCard.g.watts) ? Number(nvCard.g.watts).toFixed(1) + " W" : "",
                           win.has(nvCard.g.vramU) ? "memory " + nvCard.g.vramU + " / " + nvCard.g.vramT + " MB" : ""]
                          .filter(s => s.length).join(" · ")
                }
                Small {
                    visible: nvCard.awake && nvCard.holders.length > 0
                    text: "kept awake by: " + nvCard.holders.join(", ")
                    color: win.cWarn
                }
                Small {
                    visible: !nvCard.awake
                    text: "uses no power"
                }
            }
            Card {
                id: igCard
                readonly property var g: win.d.ig || ({})
                visible: !!win.d.ig
                KV {
                    k: "Intel (integrated)"
                    v: win.has(igCard.g.busy) ? igCard.g.busy + "%" : win.none()
                }
                Small {
                    text: "clock " + (win.has(igCard.g.freq) ? igCard.g.freq : win.none())
                          + (win.has(igCard.g.max) ? " of " + igCard.g.max : "") + " MHz"
                }
            }
        }
    }

    Component {
        id: secEnergy
        ColumnLayout {
            id: en
            readonly property var b: win.d.bat || ({})
            readonly property bool onBat: !!win.d.bat && !b.ac
            spacing: 6
            visible: !!win.d.bat
            SecTitle { text: win.title("energy", "Energy") }
            KV {
                k: en.onBat ? "On battery" : (en.b.status === "Charging" ? "Charging" : "Plugged in")
                v: win.has(en.b.watts) ? Number(en.b.watts).toFixed(1) + " W" : (en.onBat ? win.none() : "")
                vColor: en.onBat ? win.lvl(en.b.watts, 20, 35) : win.cText
            }
            Spark { visible: en.onBat; values: win.hWatts; color: win.cWarn }
            Small {
                text: [en.onBat && win.duration(en.b.mins) ? "left: ~" + win.duration(en.b.mins) : "",
                       !en.onBat && en.b.status === "Charging" && win.duration(en.b.mins) ? "full in ~" + win.duration(en.b.mins) : "",
                       !en.onBat && en.b.status === "Full" ? "charged" : "",
                       win.has(en.b.health) ? "battery health " + en.b.health + "%" : "",
                       win.has(en.b.cycles) ? en.b.cycles + " cycles" : ""]
                      .filter(s => s.length).join(" · ")
            }
            Small {
                text: win.hint("energy", "the power graph works only on battery")
                visible: !en.onBat && text.length > 0
                font.pixelSize: win.fs("small", 12) - 1
                opacity: 0.8
            }
        }
    }

    Component {
        id: secIo
        ColumnLayout {
            spacing: 6
            SecTitle { text: win.title("io", "Fans · network · disk") }
            KV {
                visible: win.list(win.d.fans).length > 0
                k: "Fans"
                v: win.list(win.d.fans).map(f => (f.l ? String(f.l).toUpperCase() + " " : "") + (win.has(f.v) ? f.v : win.none())).join(" · ") + " rpm"
            }
            KV {
                k: "Network"
                v: "↓ " + win.speed(win.d.rx) + "   ↑ " + win.speed(win.d.tx)
            }
            Spark { values: win.hNet; color: win.cAccent2; implicitHeight: 24 }
            KV {
                k: "Disk"
                v: "read " + win.speed(win.d.rd) + " · write " + win.speed(win.d.wr)
            }
            Small {
                text: win.gb(win.d.diskFree) + " GB free on " + win.get("sensors.disk", "/")
            }
        }
    }

    Rectangle {
        id: card
        width: parent.width
        implicitHeight: body.implicitHeight + 2 * win.get("panel.padding", 16)
        radius: win.has(win.obj(win.get("panel.border", null)).radius) ? Number(win.get("panel.border.radius", 22)) : 22
        color: win.alpha(win.cBg, win.get("panel.opacity", 0.92))
        opacity: win.shown
        transform: Translate { y: (1 - win.shown) * -win.get("panel.slide", 10) }

        focus: win.open
        Keys.onEscapePressed: win.open = false

        Border {
            anchors.fill: parent
            z: 100
        }

        ColumnLayout {
            id: body
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: win.get("panel.padding", 16) }
            spacing: win.get("panel.spacing", 16)

            Repeater {
                model: win.sections
                delegate: Loader {
                    required property string modelData
                    Layout.fillWidth: true
                    visible: win.sectionComp(modelData) !== null
                    sourceComponent: win.sectionComp(modelData)
                }
            }

            Text {
                visible: win.d.cpu === undefined
                Layout.alignment: Qt.AlignHCenter
                text: win.get("labels.loading", "collecting data…")
                color: win.cSub
                font.family: win.textFont
                font.pixelSize: win.fs("small", 12)
            }
        }
    }
}
