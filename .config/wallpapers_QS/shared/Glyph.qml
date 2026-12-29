import QtQuick

// Іконка з Nerd Font, вирівняна за САМИМ МАЛЮНКОМ. У шрифті під іконку відведено 0.6 кегля, а малюнок сягає 1.0,
// тому звичайний Text зсуває її праворуч і вона залазить на сусідній текст. Тут центр малюнка = центр елемента.
//
// Оживає, коли курсор заходить на кнопку: у кожного знака свій рух — дзвіночок гойдається, шестерня обертається,
// геймпад трясеться, динамік пульсує. Кнопка визначається сама (найближчий не-рядок над іконкою) або задається area.
Item {
    id: g
    property alias text: t.text
    property alias font: t.font
    property alias color: t.color
    property bool alive: true
    property Item area: null
    readonly property Item host: { let p = area || parent; while (!area && p && p.spacing !== undefined) p = p.parent; return p && p.height <= 130 ? p : g }
    property bool hot: hh.hovered
    implicitWidth: Math.ceil(t.font.pixelSize)
    implicitHeight: Math.ceil(t.font.pixelSize * 1.2)
    HoverHandler { id: hh; parent: g.host; enabled: g.alive }

    readonly property string move: {
        const s = t.text
        for (const k in g.moves) if (g.moves[k].includes(s)) return k
        return "hop"
    }
    readonly property var moves: ({
        swing: ["󰂚", "󰂛", "󰂜", "\uf0f3", "\uf1f6", "󰌵", "\uf0eb", "󰍹", "󰏘", "\uf1fc"],
        spin: ["󰒓", "\uf013", "󰑓", "󰑐", "\uf01e", "\uf021", "\uf185", "󰃟", "󰃠", "󰖨", "󰅖", "\uf00d", "󰗽"],
        shake: ["󰊴", "\uf11b", "󰌌", "\uf11c", "󰄛", "󰩺", "\uf1f8", "󰆴", "󰀦"],
        beat: ["󰕾", "󰖀", "󰕿", "󰖁", "\uf028", "\uf027", "\uf026", "󰂯", "󰂱", "󰂲", "󰍬", "󰍭", "\uf130", "󰤨", "󰖩", "󰐥", "\uf011", "󰓅", "󰁹", "󱊣", "󰂄", "\uf004", "\uf005", "󰝚"],
        blink: ["󰄀", "󰹑", "󰈈", "\uf030", "\uf06e", "󰍉", "\uf002"],
        right: ["\uf051", "\uf04b", "󰐊", "󰒭", "\uf054", "󰅂", "\uf074", "󰗼", "󰍃"],
        left: ["\uf048", "󰒮", "\uf053", "󰅁"],
        up: ["󰛳", "󰈀", "󱘖", "󰇚", "󰕒", "\uf0aa", "󰅃", "󰖔"]
    })
    property real k: 1                          // 0 → 1 — один помах
    function play() { if (alive) kA.restart() }
    onHotChanged: if (hot) play()
    NumberAnimation { id: kA; target: g; property: "k"; from: 0; to: 1; duration: g.move === "spin" ? 760 : g.move === "swing" ? 900 : 560 }
    readonly property real tail: (1 - k) * (1 - k)
    readonly property real arc: Math.sin(Math.PI * k)
    transform: [
        Rotation { origin.x: g.width / 2; origin.y: g.move === "swing" ? 0 : g.height / 2
                   angle: g.k >= 1 ? 0 : g.move === "swing" ? 24 * Math.sin(g.k * 18) * g.tail : g.move === "spin" ? 360 * (1 - Math.pow(1 - g.k, 3)) : g.move === "shake" ? 13 * Math.sin(g.k * 26) * g.tail : 0 },
        Scale { origin.x: g.width / 2; origin.y: g.height / 2
                xScale: g.k >= 1 ? 1 : g.move === "beat" ? 1 + 0.24 * Math.abs(Math.sin(g.k * 6.2832)) * (1 - g.k) : g.move === "hop" ? 1 + 0.10 * g.arc : g.move === "blink" ? 1 + 0.08 * g.arc : 1
                yScale: g.k >= 1 ? 1 : g.move === "blink" ? 1 - 0.75 * Math.exp(-Math.pow((g.k - 0.28) / 0.10, 2)) : g.move === "beat" ? 1 + 0.24 * Math.abs(Math.sin(g.k * 6.2832)) * (1 - g.k) : g.move === "hop" ? 1 + 0.10 * g.arc : 1 },
        Translate { x: g.k >= 1 ? 0 : (g.move === "right" ? 1 : g.move === "left" ? -1 : 0) * g.width * 0.20 * Math.sin(g.k * 9.4) * (1 - g.k)
                    y: g.k >= 1 ? 0 : g.move === "up" ? -g.height * 0.17 * Math.sin(g.k * 9.4) * (1 - g.k) : g.move === "hop" ? -g.height * 0.13 * Math.sin(g.k * 9.4) * (1 - g.k) : 0 }
    ]
    TextMetrics { id: m; font: t.font; text: t.text }
    Text {
        id: t
        readonly property rect ink: m.tightBoundingRect
        x: Math.round((g.width - ink.width) / 2 - ink.x)
        y: Math.round((g.height - ink.height) / 2 - ink.y - baselineOffset)
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 16
        color: "#ffffff"
        textFormat: Text.PlainText
    }
}
