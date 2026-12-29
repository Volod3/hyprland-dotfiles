import QtQuick

// Іконка з Nerd Font, вирівняна за САМИМ МАЛЮНКОМ. У шрифті під іконку відведено 0.6 кегля, а малюнок сягає 1.0,
// тому звичайний Text зсуває її праворуч і вона залазить на сусідній текст. Тут центр малюнка = центр елемента.
Item {
    id: g
    property alias text: t.text
    property alias font: t.font
    property alias color: t.color
    implicitWidth: Math.ceil(t.font.pixelSize)
    implicitHeight: Math.ceil(t.font.pixelSize * 1.2)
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
