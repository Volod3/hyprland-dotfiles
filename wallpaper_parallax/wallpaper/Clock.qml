import Quickshell
import QtQuick

// settings.json -> clock
Item {
    id: root

    required property var cfg
    required property var parallax

    function opt(k, d) { return cfg[k] !== undefined ? cfg[k] : d; }
    function fontOpt(k, d) { const f = cfg.font; return (f && f[k] !== undefined) ? f[k] : d; }

    readonly property string format: opt("format", "hh:mm")
    readonly property bool centered: opt("anchor", "top-left") === "center"

    z: parallax.zOf(cfg)
    readonly property real depth: parallax.depthOf(cfg)

    width: label.implicitWidth
    height: label.implicitHeight
    x: opt("x", 0) - (centered ? width / 2 : 0)
    y: opt("y", 0) - (centered ? height / 2 : 0)
    transform: Translate { x: root.parallax.dx(root.depth); y: root.parallax.dy(root.depth) }

    SystemClock {
        id: clock
        precision: /s/.test(root.format) ? SystemClock.Seconds : SystemClock.Minutes
    }

    Text {
        id: label
        text: Qt.formatDateTime(clock.date, root.format)
        color: root.opt("color", "#ffffff")
        font.family: root.fontOpt("family", "")
        font.pixelSize: root.fontOpt("size", 120)
        font.bold: root.fontOpt("bold", true)
    }
}
