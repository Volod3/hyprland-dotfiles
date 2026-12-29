import QtQuick

// Поверхня з матеріалу теми (tile.frag): kind 0 — плитка, 1 — повзунок, 2 — хвиля плеєра.
// Рух іде покадрово, тож частота завжди така, як в екрана (60, 144, 240 Гц…); поки нічого не рухається — не малює взагалі.
ShaderEffect {
    id: s
    property bool checked: false
    property bool hot: false
    property bool live: true               // панель відкрита
    property bool run: false               // рухатись постійно (хвиля плеєра)
    property bool instant: false           // повзунок тягнуть — без наздоганяння
    property point at: Qt.point(-999, -999)
    property real value: 0

    property vector2d sz: Qt.vector2d(width, height)
    property vector2d mouse: Qt.vector2d(at.x, at.y)
    property real r: 22
    property real style: Skin.style
    property real kind: 0
    property real on: checked ? 1 : 0
    property real hov: hot ? 1 : 0
    property real t: seed * 0.37
    property real frac: value
    property real amp: 0
    property real seed: 1
    property color c1: Skin.c1
    property color c2: Skin.style === 1 ? Skin.c1 : Skin.c2
    property color base: "transparent"
    property color ink: "#ffffff"
    Behavior on on { NumberAnimation { id: onA; duration: Skin.style === 5 ? 900 : Skin.style === 2 ? 520 : 420; easing.type: Skin.style === 5 ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 0.7 } }
    Behavior on hov { NumberAnimation { duration: 240; easing.type: Easing.OutQuad } }
    Behavior on frac { enabled: !s.instant; NumberAnimation { duration: 420; easing.type: Easing.OutQuint } }
    FrameAnimation { running: s.live && s.visible && s.style !== 1 && (s.run || s.hov > 0.01 || onA.running); onTriggered: s.t += Math.min(0.05, frameTime) }
    blending: true
    fragmentShader: Qt.resolvedUrl("tile.frag.qsb")
}
