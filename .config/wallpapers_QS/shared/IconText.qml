import QtQuick

// «значок  підпис» одним рядком. Значок малює Glyph своїм шрифтом: якщо покласти його в один Text із підписом,
// Qt шукає значок перебором по всіх встановлених шрифтах (сотні), і кожен такий напис коштує 10–40 мс — вікно смикається.
Row {
    id: it
    property string icon: ""
    property alias text: t.text
    property alias font: t.font
    property alias color: t.color
    property real iconK: 1.12
    spacing: Math.round(t.font.pixelSize * 0.5)
    Glyph { visible: it.icon !== ""; anchors.verticalCenter: parent.verticalCenter; text: it.icon; color: t.color; font.pixelSize: Math.round(t.font.pixelSize * it.iconK) }
    Text { id: t; anchors.verticalCenter: parent.verticalCenter }
}
