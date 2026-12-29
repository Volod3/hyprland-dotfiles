import Quickshell
import QtQuick

// ===== CLOCK =====
Item {
    id: root

    required property var cfg        // settings.json -> clock
    required property var parallax   // модуль Parallax

    function opt(k, d) { return cfg[k] !== undefined ? cfg[k] : d; }
    function fontOpt(k, d) { const f = cfg.font; return (f && f[k] !== undefined) ? f[k] : d; }

    // формат як у Qt.formatDateTime: "hh:mm", "hh:mm:ss", "dd.MM  hh:mm" ...
    readonly property string format: opt("format", "hh:mm")
    readonly property bool centered: opt("anchor", "top-left") === "center"   // true = x/y — це центр годинника

    // ===== ПОЗИЦІЯ МІЖ ШАРАМИ + ПАРАЛАКС =====
    z: parallax.zOf(cfg)
    readonly property real depth: parallax.depthOf(cfg)

    width: dots ? dotRow.implicitWidth : row.implicitWidth
    height: dots ? dotRow.implicitHeight : row.implicitHeight
    // координати й розмір задано для 1920×1080 — на іншому екрані масштабуються
    readonly property real fx: parallax.width > 0 ? parallax.width / 1920 : 1
    readonly property real fy: parallax.height > 0 ? parallax.height / 1080 : 1
    scale: Math.min(fx, fy); transformOrigin: centered ? Item.Center : Item.TopLeft
    x: opt("x", 0) * fx - (centered ? width / 2 : 0)
    y: opt("y", 0) * fy - (centered ? height / 2 : 0)
    transform: Translate { x: root.parallax.dx(root.depth); y: root.parallax.dy(root.depth) }

    // оновлюється рівно на зміні хвилини (або секунди, якщо в форматі є секунди),
    // а не раз на секунду з запізненням до 1 с, як було з Timer
    SystemClock {
        id: clock
        precision: /s/.test(root.format) ? SystemClock.Seconds : SystemClock.Minutes
    }

    // ===== ШРИФТ =====
    // font.weight: 100..900 (для змінних шрифтів типу Comfortaa/Outfit); якщо нема — bold true/false
    property font clockFont: Qt.font({
        family: fontOpt("family", ""),
        pixelSize: fontOpt("size", 120),
        weight: fontOpt("weight", fontOpt("bold", true) ? Font.Bold : Font.Normal),
        styleName: fontOpt("style", "")      // назва стилю зі шрифту: "Bold", "Light"... (надійніше для змінних шрифтів)
    })
    // кожна цифра — у клітинці ширини найширшої цифри, тож годинник не «стрибає»,
    // навіть якщо в шрифті цифри різної ширини ("monoDigits": false — вимкнути)
    readonly property bool monoDigits: opt("monoDigits", true)
    readonly property real digitWidth: {
        let w = 0 * metrics.height + (metrics.font.family ? 0 : 0)      // читаємо властивості метрик — ширина перераховується, коли тема змінила шрифт
        for (let i = 0; i < 10; i++) w = Math.max(w, metrics.advanceWidth(String(i)))
        return w
    }
    FontMetrics { id: metrics; font: root.clockFont }

    readonly property int halo: cfg.shadow !== undefined ? Text.Raised : Text.Normal      // "shadow": колір — тінь під цифрами на строкатому тлі
    readonly property string timeText: Qt.formatDateTime(clock.date, root.format)

    // ===== КРАПКОВА МАТРИЦЯ ("dots": true, тема Nothing) =====
    // 5×7 круглих крапок на цифру; на зміні хвилини зайві крапки гаснуть, нові — розгоряються
    readonly property bool dots: opt("dots", false) === true
    readonly property var glyphs: ["01110100011001110101110011000101110", "00100011000010000100001000010001110", "01110100010000100010001000100011111",
        "11111000100010000010000011000101110", "00010001100101010010111110001000010", "11111100001111000001000011000101110", "00110010001000011110100011000101110",
        "11111000010001000100010000100001000", "01110100011000101110100011000101110", "01110100011000101111000010001001100"]
    readonly property real pitch: opt("pitch", 30)
    Row {
        id: dotRow
        visible: root.dots; spacing: root.pitch
        Repeater {
            model: root.dots ? root.timeText.length : 0
            Item {
                id: dc
                required property int index
                readonly property string ch: root.timeText.charAt(index)
                readonly property bool sep: ch === ":"
                width: (sep ? 1 : 5) * root.pitch; height: 7 * root.pitch
                Repeater {
                    model: dc.sep ? 2 : 35
                    Rectangle {
                        required property int index
                        readonly property bool lit: dc.sep || (root.glyphs[Number(dc.ch)] || "")[index] === "1"
                        width: root.pitch * 0.86; height: width; radius: width / 2; color: root.opt("color", "#ffffff")
                        x: (dc.sep ? 0 : index % 5) * root.pitch + root.pitch * 0.07; y: (dc.sep ? 2 + index * 2 : Math.floor(index / 5)) * root.pitch + root.pitch * 0.07
                        scale: lit ? 1 : 0.16; opacity: lit ? 1 : 0.14
                        Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutBack } }
                        Behavior on opacity { NumberAnimation { duration: 300 } }
                    }
                }
            }
        }
    }

    Row {
        id: row
        visible: !root.dots
        Repeater {
            model: root.dots ? 0 : root.timeText.length
            Item {
                id: cell
                required property int index
                readonly property string ch: root.timeText.charAt(index)
                readonly property bool digit: root.monoDigits && ch >= "0" && ch <= "9"
                width: digit ? root.digitWidth : b.implicitWidth
                height: b.implicitHeight
                // нова цифра проступає рівно на місці старої: нічого не сунеться й не стрибає
                property string now: ""
                property string was: ""
                property real k: 1
                Component.onCompleted: now = ch
                onChChanged: { if (now === "") return; was = now; now = ch; fade.restart() }
                // перехід цифри — 8 кроків, а не кожен кадр екрана: з секундами це раніше тримало відеочіп зайнятим третину часу
                Timer { id: fade; property int n: 0; interval: 33; repeat: true
                        function restart() { n = 0; cell.k = 0; running = true }
                        onTriggered: { n++; const x = n / 8; cell.k = x * x * (3 - 2 * x); if (n >= 8) running = false } }
                Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; color: root.opt("color", "#ffffff"); font: root.clockFont; style: root.halo; styleColor: root.opt("shadow", "#000000"); text: cell.was; opacity: 1 - cell.k; visible: cell.k < 1 }
                Text { id: b; anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; color: root.opt("color", "#ffffff"); font: root.clockFont; style: root.halo; styleColor: root.opt("shadow", "#000000"); text: cell.now || cell.ch; opacity: cell.k }
            }
        }
    }
}
