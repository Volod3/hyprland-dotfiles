import QtQuick

// «Рідке скло». Самостійна поверхня (tint) або накладка на Rectangle: додай усередину  Glass {}  — отримає грань і лінзу.
//   hang: true — «бульбашка» верхньої панелі (ширина з похилими боками по 28 px)
ShaderEffect {
    property vector2d sz: Qt.vector2d(width, height)
    property real r: parent && parent.radius !== undefined ? parent.radius : 0
    property real hang: 0
    property color tint: "transparent"
    property color glow: "transparent"
    property real rim: 0.5
    property real lens: 5
    property vector2d mouse: Qt.vector2d(-999, -999)
    property real style: Skin.style      // матеріал теми
    property color c1: Skin.c1
    property color c2: Skin.c2
    property real ox: 0                  // лівий край на екрані: діоди, зорі й бульбашки матеріалу не їдуть разом із краєм
    property real lit: 0                 // світло від курсора
    anchors.fill: parent
    blending: true
    fragmentShader: Qt.resolvedUrl("glass.frag.qsb")
}
