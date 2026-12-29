import QtQuick

// Поверхня з рідкого скла: заломлення по краю (потрібен Backdrop), світло під курсором, відблиск при відкритті.
//   Liquid { backdrop: bd; at: Qt.point(x, y); tint: …; glow: …; shine: card.on }      at — місце картки на екрані
ShaderEffect {
    id: l
    property var backdrop: null
    property point at: Qt.point(0, 0)
    property bool shine: false                 // стало true — пробігає відблиск
    property vector2d sz: Qt.vector2d(width, height)
    property vector2d pos: Qt.vector2d(at.x, at.y)
    property vector2d scr: backdrop ? Qt.vector2d(backdrop.size.width, backdrop.size.height) : Qt.vector2d(1920, 1080)
    property vector2d mouse: Qt.vector2d(hh.point.position.x, hh.point.position.y)
    property color tint: "transparent"
    property color glow: "transparent"
    property real r: parent && parent.radius !== undefined ? parent.radius : 0
    property real rim: 0.75
    property real band: 24
    property real bend: 44
    property real lit: hh.hovered ? 1 : 0
    property real sheen: 0
    property real style: Skin.style      // матеріал теми
    property color c1: Skin.c1
    property color c2: Skin.c2
    property real gain: 1.05
    property real ready: backdrop && backdrop.shot ? 1 : 0
    property variant src: backdrop ? backdrop.src : null
    Behavior on lit { NumberAnimation { duration: 260 } }
    onShineChanged: if (shine) sweep.restart()
    NumberAnimation { id: sweep; target: l; property: "sheen"; from: 0; to: 1; duration: 900; easing.type: Easing.InOutSine }
    HoverHandler { id: hh; parent: l.parent }
    anchors.fill: parent
    blending: true
    fragmentShader: Qt.resolvedUrl("liquid.frag.qsb")
}
