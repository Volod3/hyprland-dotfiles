import QtQuick

// Картка поруч із петом: сама тримається біля нього й не вилазить за край екрана.
Rectangle {
    property rect near
    property size room
    property bool beside: false
    readonly property real wantX: beside ? (near.x + near.width + width + 14 < room.width ? near.x + near.width + 6 : near.x - width - 6) : near.x + near.width / 2 - width / 2
    readonly property real wantY: beside ? near.y + near.height - height - 8 : near.y - height - 4
    x: Math.round(Math.max(10, Math.min(room.width - width - 10, wantX))); y: Math.round(Math.max(10, Math.min(room.height - height - 10, wantY)))
    radius: 16; color: "#f0121829"; border { width: 1; color: Qt.alpha(Skin.c1, 0.45) }
}
