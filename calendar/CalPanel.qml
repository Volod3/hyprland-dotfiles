import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts

// ZaZe0_NotO
PanelWindow {
    id: win

    property bool open: false
    property real closedAt: 0
    property var cfg: ({})

    property var now: new Date()
    property int viewY: now.getFullYear()
    property int viewM: now.getMonth()
    property var sel: null
    property var hover: null

    function toggle() {
        if (!open && Date.now() - closedAt < 400) return
        open = !open
    }
    function goToday() { now = new Date(); viewY = now.getFullYear(); viewM = now.getMonth(); sel = null }
    onOpenChanged: {
        if (!open) closedAt = Date.now()
        else goToday()
    }
    Timer {
        interval: 1000
        repeat: true
        running: win.open
        onTriggered: win.now = new Date()
    }
    function shiftMonth(k) {
        let m = viewM + k, y = viewY
        while (m < 0) { m += 12; y-- }
        while (m > 11) { m -= 12; y++ }
        viewM = m; viewY = y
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
        path: Quickshell.shellPath("calendar.json")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                win.cfg = JSON.parse(win.stripJsonc(text()))
            } catch (e) {
                console.warn("[calendar] calendar.json: " + e)
            }
        }
    }

    function isList(v) { return !!v && typeof v !== "string" && typeof v.length === "number" }
    function list(v) { return isList(v) ? Array.prototype.slice.call(v) : [] }
    function obj(v) { return (v && typeof v === "object" && !isList(v)) ? v : ({}) }
    function has(v) { return v !== null && v !== undefined && v !== "" && !isNaN(Number(v)) }
    function get(path, def) {
        let o = cfg
        const parts = String(path).split(".")
        for (let i = 0; i < parts.length; i++) {
            if (o === null || o === undefined || typeof o !== "object") return def
            o = o[parts[i]]
        }
        return (o === undefined || o === null) ? def : o
    }
    function num(path, def) { const v = Number(get(path, def)); return isNaN(v) ? def : v }
    function txt(key, def) { return String(get("labels." + key, def)) }

    readonly property var defaults: ({
        background: "#0f2236", card: "#1b3550", accent: "#f2b48c", accent2: "#5ec4d8",
        onAccent: "#2a1a12", text: "#f3ece6", subtext: "#9fb3c4", holiday: "#f2b48c",
        weekend: "#5ec4d8", track: "#14ffffff"
    })
    function col(name, fb) {
        const s = String(name === undefined || name === null || name === "" ? (fb || "text") : name)
        const pal = obj(get("colors", null))
        if (pal[s] !== undefined) return Qt.color(pal[s])
        if (defaults[s] !== undefined) return Qt.color(defaults[s])
        return Qt.color(s)
    }
    function alpha(c, a) { const q = Qt.color(c); return Qt.rgba(q.r, q.g, q.b, q.a * a) }
    function css(c, a) {
        const q = Qt.color(c)
        return "rgba(" + Math.round(q.r * 255) + "," + Math.round(q.g * 255) + "," + Math.round(q.b * 255) + ","
            + (q.a * (a === undefined ? 1 : a)).toFixed(3) + ")"
    }
    readonly property color cBg: col("background")
    readonly property color cCard: col("card")
    readonly property color cAccent: col("accent")
    readonly property color cAccent2: col("accent2")
    readonly property color cOnAccent: col("onAccent")
    readonly property color cText: col("text")
    readonly property color cSub: col("subtext")
    readonly property color cHoliday: col("holiday")
    readonly property color cWeekend: col("weekend")
    readonly property color cTrack: col("track")

    readonly property string textFont: get("fonts.text", "")
    readonly property string numFont: get("fonts.numbers", "") || textFont
    function fs(key, def) { return Math.round(num("fonts.sizes." + key, def)) }

    readonly property var monthsNom: list(get("labels.months", null)).length === 12 ? list(get("labels.months", null))
        : ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    readonly property var monthsGen: list(get("labels.monthsOf", null)).length === 12 ? list(get("labels.monthsOf", null))
        : ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    readonly property var wdShort: list(get("labels.weekdays", null)).length === 7 ? list(get("labels.weekdays", null))
        : ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
    readonly property var wdFull: list(get("labels.weekdaysFull", null)).length === 7 ? list(get("labels.weekdaysFull", null))
        : ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    function dow(d) { return (d.getDay() + 6) % 7 }
    function isWeekend(d) { return dow(d) >= 5 }
    function sameDay(a, b) { return !!a && !!b && a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate() }
    function dayNum(d) { return Math.round(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) / 86400000) }
    function daysBetween(a, b) { return dayNum(b) - dayNum(a) }
    function pad(n) { return (n < 10 ? "0" : "") + n }
    function plural(n, one, few, many) { return Math.abs(n) === 1 ? one : many }
    function days(n) { return n + " " + plural(n, txt("day1", "day"), txt("day2", "days"), txt("day5", "days")) }
    function longDate(d) { return wdFull[dow(d)] + ", " + d.getDate() + " " + monthsGen[d.getMonth()] }
    function isoWeek(d) {
        const t = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 3 - dow(d))
        const w1 = new Date(t.getFullYear(), 0, 4)
        return 1 + Math.round((daysBetween(w1, t) - 3 + dow(w1)) / 7)
    }

    // Orthodox Easter. don't ask, it just works
    function easter(y) {
        const a = y % 4, b = y % 7, c = y % 19
        const d = (19 * c + 15) % 30, e = (2 * a + 4 * b - d + 34) % 7
        const m = Math.floor((d + e + 114) / 31), day = ((d + e + 114) % 31) + 1
        return new Date(y, m - 1, day + 13)
    }
    function buildYear(y) {
        const out = ({})
        function add(m, d, name, color) {
            const k = m + "-" + d
            if (!out[k]) out[k] = []
            out[k].push({ name: String(name || ""), color: String(color || "") })
        }
        const groups = ["holidays.list", "holidays.my"]
        for (let g = 0; g < groups.length; g++) {
            const arr = list(get(groups[g], null))
            for (let i = 0; i < arr.length; i++) {
                const h = obj(arr[i])
                const p = String(h.date || "").split("-").map(Number)
                if (p.length === 2) add(p[0], p[1], h.name, h.color)
                else if (p.length === 3 && p[0] === y) add(p[1], p[2], h.name, h.color)
            }
        }
        if (get("holidays.easter", true) !== false) {
            const e = easter(y)
            add(e.getMonth() + 1, e.getDate(), txt("easter", "Easter"), "")
            const t = new Date(e.getFullYear(), e.getMonth(), e.getDate() + 49)
            add(t.getMonth() + 1, t.getDate(), txt("trinity", "Trinity Sunday"), "")
        }
        return out
    }
    property var holCache: ({})
    onCfgChanged: holCache = ({})
    function hol(d) {
        const c = holCache, y = d.getFullYear()
        if (!c[y]) c[y] = buildYear(y)
        return c[y][(d.getMonth() + 1) + "-" + d.getDate()] || []
    }
    function holNames(d) { return hol(d).map(h => h.name).join(" · ") }
    function holColor(d) { const h = hol(d); return h.length && h[0].color ? col(h[0].color) : cHoliday }

    readonly property string todayKey: now.getFullYear() + "-" + now.getMonth() + "-" + now.getDate()
    readonly property var upcoming: {
        const _k = todayKey, _c = holCache
        const n = Math.max(0, Math.round(num("upcoming.count", 4)))
        const res = []
        const base = new Date(now.getFullYear(), now.getMonth(), now.getDate())
        for (let i = 1; i <= 400 && res.length < n; i++) {
            const d = new Date(base.getFullYear(), base.getMonth(), base.getDate() + i)
            const h = hol(d)
            if (h.length) res.push({ date: d, name: h.map(x => x.name).join(" · "), color: h[0].color, inDays: i })
        }
        return res
    }

    readonly property var moon: {
        const syn = 29.530588853
        const ref = Date.UTC(2000, 0, 6, 18, 14)
        const age = (((now.getTime() - ref) / 86400000) % syn + syn) % syn
        const ph = age / syn
        const idx = Math.floor(ph * 8 + 0.5) % 8
        const names = list(get("labels.moonPhases", null)).length === 8 ? list(get("labels.moonPhases", null))
            : ["New moon", "Waxing crescent", "First quarter", "Waxing gibbous", "Full moon", "Waning gibbous", "Last quarter", "Waning crescent"]
        return {
            icon: ["🌑", "🌒", "🌓", "🌔", "🌕", "🌖", "🌗", "🌘"][idx],
            name: names[idx],
            illum: Math.round((1 - Math.cos(2 * Math.PI * ph)) / 2 * 100),
            toFull: Math.round(((0.5 - ph + 1) % 1) * syn),
            toNew: Math.round((1 - ph) * syn) % 30
        }
    }

    property real shown: open ? 1 : 0
    Behavior on shown { NumberAnimation { duration: win.num("panel.animMs", 180); easing.type: Easing.OutCubic } }
    visible: shown > 0.001

    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "calendar"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0

    readonly property string edge: String(get("panel.edge", "right"))
    anchors {
        top: true
        right: win.edge === "right"
        left: win.edge === "left"
    }
    margins {
        top: win.num("panel.marginTop", 8)
        right: win.num("panel.marginRight", 10)
        left: win.num("panel.marginLeft", 10)
    }
    implicitWidth: num("panel.width", 340)
    implicitHeight: card.implicitHeight

    HyprlandFocusGrab {
        windows: [win]
        active: win.open && win.visible
        onCleared: win.open = false
    }

    component Small: Text {
        color: win.cSub
        font.family: win.textFont
        font.pixelSize: win.fs("small", 12)
        wrapMode: Text.WordWrap
    }
    component Title: Text {
        color: win.cSub
        font.family: win.textFont
        font.pixelSize: win.fs("section", 11)
        font.bold: true
        font.letterSpacing: 1.2
        font.capitalization: Font.AllUppercase
    }
    component Card: Rectangle {
        default property alias content: inner.data
        implicitHeight: inner.implicitHeight + 20
        radius: 12
        color: win.alpha(win.cCard, win.num("panel.cardOpacity", 0.85))
        ColumnLayout {
            id: inner
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10; leftMargin: 12; rightMargin: 12 }
            spacing: 3
        }
    }
    component NavBtn: Rectangle {
        property string label: ""
        signal clicked()
        implicitWidth: 28
        implicitHeight: 28
        radius: 14
        color: navMa.containsMouse ? win.alpha(win.cAccent, 0.9) : win.alpha(win.cCard, 0.9)
        Behavior on color { ColorAnimation { duration: 120 } }
        Text {
            anchors.centerIn: parent
            text: parent.label
            color: navMa.containsMouse ? win.cOnAccent : win.cText
            font.pixelSize: 16
            font.bold: true
        }
        MouseArea {
            id: navMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.clicked()
        }
    }

    component Border: Canvas {
        readonly property var b: win.obj(win.get("panel.border", null))
        readonly property real bw: win.has(b.width) ? Number(b.width) : 2
        readonly property real rad: win.has(b.radius) ? Number(b.radius) : 22
        readonly property color c1: win.col(b.color, "accent")
        readonly property color c2: b.color2 === "" ? c1 : win.col(b.color2, "accent2")
        readonly property real op: win.has(b.opacity) ? Number(b.opacity) : 0.85
        readonly property int glow: Math.round(win.has(b.glow) ? Number(b.glow) : 5)
        readonly property color glowCol: win.col(b.glowColor, "accent2")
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

    readonly property var sections: {
        const s = list(get("sections", null))
        return s.length ? s.map(String) : ["clock", "month", "day", "counters", "upcoming"]
    }
    function sectionComp(name) {
        switch (name) {
        case "clock": return secClock
        case "month": return secMonth
        case "day": return secDay
        case "counters": return secCounters
        case "upcoming": return secUpcoming
        }
        return null
    }

    Component {
        id: secClock
        ColumnLayout {
            spacing: 0
            RowLayout {
                spacing: 2
                Text {
                    text: win.pad(win.now.getHours()) + ":" + win.pad(win.now.getMinutes())
                    color: win.cText
                    font.family: win.numFont
                    font.pixelSize: win.fs("clock", 46)
                    font.bold: true
                }
                Text {
                    visible: win.get("clock.seconds", true) !== false
                    Layout.alignment: Qt.AlignBottom
                    Layout.bottomMargin: win.fs("clock", 46) * 0.16
                    text: ":" + win.pad(win.now.getSeconds())
                    color: win.cAccent
                    font.family: win.numFont
                    font.pixelSize: Math.round(win.fs("clock", 46) * 0.45)
                    font.bold: true
                }
            }
            Text {
                text: win.longDate(win.now) + " " + win.now.getFullYear()
                color: win.cSub
                font.family: win.textFont
                font.pixelSize: win.fs("label", 14)
            }
            Text {
                visible: text.length > 0
                Layout.topMargin: 3
                text: win.holNames(win.now) ? "✦ " + win.holNames(win.now) : ""
                color: win.holColor(win.now)
                font.family: win.textFont
                font.pixelSize: win.fs("label", 14)
                font.bold: true
            }
        }
    }

    Component {
        id: secMonth
        ColumnLayout {
            id: monthSec
            spacing: 6
            readonly property bool weeks: win.get("grid.weekNumbers", true) !== false
            readonly property real cell: win.num("grid.cell", 36)
            readonly property var first: new Date(win.viewY, win.viewM, 1)
            readonly property int lead: win.dow(first)
            readonly property int inMonth: new Date(win.viewY, win.viewM + 1, 0).getDate()
            readonly property int rows: win.get("grid.fixedRows", false) === true ? 6 : Math.ceil((lead + inMonth) / 7)

            RowLayout {
                spacing: 6
                Text {
                    Layout.fillWidth: true
                    text: win.monthsNom[win.viewM] + (win.viewY !== win.now.getFullYear() || win.get("grid.alwaysYear", true) !== false ? "  " + win.viewY : "")
                    color: win.cText
                    font.family: win.textFont
                    font.pixelSize: win.fs("title", 17)
                    font.bold: true
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.goToday()
                    }
                }
                NavBtn { label: "‹"; onClicked: win.shiftMonth(-1) }
                NavBtn { label: "•"; onClicked: win.goToday() }
                NavBtn { label: "›"; onClicked: win.shiftMonth(1) }
            }

            Item {
                Layout.fillWidth: true
                implicitHeight: grid.implicitHeight

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: ev => win.shiftMonth(ev.angleDelta.y > 0 ? -1 : 1)
                }

                Column {
                    id: grid
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 2

                    Row {
                        spacing: 2
                        Text {
                            visible: monthSec.weeks
                            width: monthSec.cell * 0.8
                            height: 20
                            horizontalAlignment: Text.AlignHCenter
                            text: win.txt("week", "wk")
                            color: win.alpha(win.cSub, 0.6)
                            font.family: win.textFont
                            font.pixelSize: win.fs("small", 12) - 1
                        }
                        Repeater {
                            model: 7
                            Text {
                                required property int index
                                width: monthSec.cell
                                height: 20
                                horizontalAlignment: Text.AlignHCenter
                                text: win.wdShort[index]
                                color: index >= 5 ? win.cWeekend : win.cSub
                                font.family: win.textFont
                                font.pixelSize: win.fs("small", 12)
                                font.bold: true
                            }
                        }
                    }

                    Repeater {
                        model: monthSec.rows
                        Row {
                            id: weekRow
                            required property int index
                            readonly property var monday: new Date(win.viewY, win.viewM, 1 - monthSec.lead + index * 7)
                            spacing: 2
                            Text {
                                visible: monthSec.weeks
                                width: monthSec.cell * 0.8
                                height: monthSec.cell
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: win.isoWeek(weekRow.monday)
                                color: win.alpha(win.cSub, 0.55)
                                font.family: win.numFont
                                font.pixelSize: win.fs("small", 12) - 1
                            }
                            Repeater {
                                model: 7
                                Rectangle {
                                    id: day
                                    required property int index
                                    readonly property var date: new Date(weekRow.monday.getFullYear(), weekRow.monday.getMonth(), weekRow.monday.getDate() + index)
                                    readonly property bool inView: date.getMonth() === win.viewM
                                    readonly property bool today: win.sameDay(date, win.now)
                                    readonly property bool picked: win.sameDay(date, win.sel)
                                    readonly property bool holiday: win.hol(date).length > 0
                                    width: monthSec.cell
                                    height: monthSec.cell
                                    radius: win.num("grid.radius", 10)
                                    opacity: inView ? 1 : win.num("grid.otherMonthOpacity", 0.3)
                                    color: today ? win.cAccent
                                         : dayMa.containsMouse ? win.alpha(win.cCard, 1)
                                         : "transparent"
                                    border.width: picked && !today ? 1.5 : 0
                                    border.color: win.cAccent2
                                    Behavior on color { ColorAnimation { duration: 100 } }

                                    Text {
                                        anchors.centerIn: parent
                                        anchors.verticalCenterOffset: day.holiday ? -2 : 0
                                        text: day.date.getDate()
                                        color: day.today ? win.cOnAccent
                                             : day.holiday ? win.holColor(day.date)
                                             : win.isWeekend(day.date) ? win.cWeekend
                                             : win.cText
                                        font.family: win.numFont
                                        font.pixelSize: win.fs("day", 14)
                                        font.bold: day.today || day.holiday
                                    }
                                    Rectangle {
                                        visible: day.holiday
                                        width: 4; height: 4; radius: 2
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 5
                                        color: day.today ? win.cOnAccent : win.holColor(day.date)
                                    }
                                    MouseArea {
                                        id: dayMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: win.hover = day.date
                                        onExited: if (win.sameDay(win.hover, day.date)) win.hover = null
                                        onClicked: {
                                            win.sel = win.sameDay(win.sel, day.date) ? null : day.date
                                            if (!day.inView) { win.viewY = day.date.getFullYear(); win.viewM = day.date.getMonth() }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: secDay
        Item {
            readonly property var d: win.hover || win.sel
            implicitHeight: dayTxt.implicitHeight
            Small {
                id: dayTxt
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                readonly property var d: parent.d
                text: {
                    if (!d) return win.txt("dayHint", "hover or click a day")
                    const k = win.daysBetween(win.now, d)
                    const when = k === 0 ? win.txt("today", "today")
                               : k === 1 ? win.txt("tomorrow", "tomorrow")
                               : k === -1 ? win.txt("yesterday", "yesterday")
                               : k > 0 ? win.txt("inPrefix", "in") + " " + win.days(k)
                               : win.days(-k) + " " + win.txt("agoSuffix", "ago")
                    const h = win.holNames(d)
                    return win.longDate(d) + (d.getFullYear() !== win.now.getFullYear() ? " " + d.getFullYear() : "")
                           + "  ·  " + when + (h ? "\n✦ " + h : "")
                }
                color: d && win.holNames(d) ? win.holColor(d) : win.cSub
            }
        }
    }

    Component {
        id: secCounters
        RowLayout {
            spacing: 8
            readonly property bool showWeek: win.get("counters.enabled", true) !== false
            readonly property bool showMoon: win.get("moon.enabled", true) !== false

            Card {
                id: weekCard
                readonly property real yearFrac: {
                    const y = win.now.getFullYear()
                    const a = new Date(y, 0, 1).getTime(), b = new Date(y + 1, 0, 1).getTime()
                    return (win.now.getTime() - a) / (b - a)
                }
                visible: parent.showWeek
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignTop
                Title { text: win.txt("weekTitle", "Soon") }
                Text {
                    readonly property int remain: 5 - win.dow(win.now)
                    text: remain <= 0 ? win.txt("weekendNow", "weekend 🎉")
                                      : win.txt("toWeekend", "till the weekend") + ": " + win.days(remain)
                    color: win.cText
                    font.family: win.textFont
                    font.pixelSize: win.fs("label", 14)
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                }
                Text {
                    readonly property int remain: win.daysBetween(win.now, new Date(win.now.getFullYear() + 1, 0, 1))
                    text: win.txt("toYearEnd", "till the new year") + ": " + win.days(remain)
                    color: win.cText
                    font.family: win.textFont
                    font.pixelSize: win.fs("label", 14)
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                }
                Rectangle {
                    visible: win.get("counters.yearBar", true) !== false
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    implicitHeight: 6
                    radius: 3
                    color: win.cTrack
                    Rectangle {
                        width: parent.width * weekCard.yearFrac
                        height: parent.height
                        radius: 3
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: win.cAccent }
                            GradientStop { position: 1; color: win.cAccent2 }
                        }
                    }
                }
                Small {
                    visible: win.get("counters.yearBar", true) !== false
                    text: win.txt("yearPassed", "year done:") + " " + Math.floor(weekCard.yearFrac * 100) + "%"
                }
            }

            Card {
                visible: parent.showMoon
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignTop
                Title { text: win.txt("moonTitle", "Moon") }
                RowLayout {
                    spacing: 8
                    Text {
                        text: win.moon.icon
                        font.family: "Noto Color Emoji"
                        font.pixelSize: win.fs("moon", 30)
                    }
                    ColumnLayout {
                        spacing: 0
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: win.moon.name
                            color: win.cText
                            font.family: win.textFont
                            font.pixelSize: win.fs("label", 14)
                            wrapMode: Text.WordWrap
                        }
                        Small { text: win.moon.illum + "% " + win.txt("lit", "lit") }
                    }
                }
                Small {
                    Layout.fillWidth: true
                    text: win.moon.toFull === 0 ? win.txt("fullToday", "full moon today")
                          : win.txt("toFull", "full moon in") + ": " + win.days(win.moon.toFull)
                }
            }
        }
    }

    Component {
        id: secUpcoming
        ColumnLayout {
            spacing: 4
            visible: win.upcoming.length > 0
            Title { text: win.txt("upcomingTitle", "Next holidays") }
            Repeater {
                model: win.upcoming
                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 10
                    Rectangle {
                        implicitWidth: 40
                        implicitHeight: 40
                        radius: 10
                        color: win.alpha(win.cCard, 0.9)
                        border.width: 1
                        border.color: win.alpha(modelData.color ? win.col(modelData.color) : win.cHoliday, 0.6)
                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: -3
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.date.getDate()
                                color: modelData.color ? win.col(modelData.color) : win.cHoliday
                                font.family: win.numFont
                                font.pixelSize: 16
                                font.bold: true
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: win.monthsGen[modelData.date.getMonth()].slice(0, 3)
                                color: win.cSub
                                font.family: win.textFont
                                font.pixelSize: 10
                            }
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            Layout.fillWidth: true
                            text: modelData.name
                            color: win.cText
                            font.family: win.textFont
                            font.pixelSize: win.fs("label", 14)
                            elide: Text.ElideRight
                        }
                        Small {
                            text: win.wdFull[win.dow(modelData.date)] + "  ·  "
                                  + (modelData.inDays === 1 ? win.txt("tomorrow", "tomorrow")
                                                            : win.txt("inPrefix", "in") + " " + win.days(modelData.inDays))
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: card
        width: parent.width
        implicitHeight: body.implicitHeight + 2 * win.num("panel.padding", 16)
        radius: win.num("panel.border.radius", 22)
        color: win.alpha(win.cBg, win.num("panel.opacity", 0.9))
        opacity: win.shown
        transform: Translate { y: (1 - win.shown) * -win.num("panel.slide", 10) }

        focus: win.open
        Keys.onEscapePressed: win.open = false
        Keys.onLeftPressed: win.shiftMonth(-1)
        Keys.onRightPressed: win.shiftMonth(1)
        Keys.onUpPressed: win.shiftMonth(-12)
        Keys.onDownPressed: win.shiftMonth(12)
        Keys.onSpacePressed: win.goToday()

        Border {
            anchors.fill: parent
            z: 100
        }

        ColumnLayout {
            id: body
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: win.num("panel.padding", 16) }
            spacing: win.num("panel.spacing", 14)

            Repeater {
                model: win.sections
                delegate: Loader {
                    required property string modelData
                    Layout.fillWidth: true
                    visible: win.sectionComp(modelData) !== null
                    sourceComponent: win.sectionComp(modelData)
                }
            }
        }
    }
}
