import QtQuick

// Таймер і секундомір над головою. Рахує від моменту запуску, тому не відстає після сну ноутбука.
Card {
    id: c
    property real raised: 0
    property real from: 0
    property real to: 0                                     // 0 — секундомір
    property real rest: 0
    signal done()
    function start(min) { from = Date.now(); to = from + min * 60000; beat() }
    function stopwatch() { if (from && !to) return stop(); from = Date.now(); to = 0; beat() }
    function stop() { from = to = 0 }
    function beat() { rest = to ? to - Date.now() : Date.now() - from; if (to && rest <= 0) { stop(); done() } }
    function pretty(ms) { const s = Math.max(0, to ? Math.ceil(ms / 1000) : Math.floor(ms / 1000)), p = n => String(n).padStart(2, "0"); return (s >= 3600 ? Math.floor(s / 3600) + ":" : "") + p(Math.floor(s / 60) % 60) + ":" + p(s % 60) }
    visible: from > 0; width: row.width + 24; height: 30; radius: 15
    readonly property real up: wantY - raised
    transform: Translate { y: -Math.min(c.raised, Math.max(0, c.y - 10)) }
    Timer { running: c.from > 0; interval: 250; repeat: true; onTriggered: c.beat() }
    Row {
        id: row; anchors.centerIn: parent; spacing: 7
        Text { text: c.to ? "󰔛" : "󱎫"; color: Skin.c1; font { family: "JetBrainsMono Nerd Font"; pixelSize: 15 } anchors.verticalCenter: parent.verticalCenter }
        Text { text: c.pretty(c.rest); color: "#f2f5ff"; font { family: Skin.sans; pixelSize: Skin.px(15); weight: Font.DemiBold; features: ({ "tnum": 1 }) } anchors.verticalCenter: parent.verticalCenter }
    }
}
