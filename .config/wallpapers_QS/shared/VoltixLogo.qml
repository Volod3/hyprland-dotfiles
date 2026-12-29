import QtQuick
import QtQuick.Shapes

// Логотип Voltix: V, у якої праве плече — блискавка. play() — ліве плече креслиться, блискавка б'є згори, від удару розходиться кільце й іскри.
// У спокої нічого не малює; під курсором блискавкою пробігає відблиск, клік — ще раз.
Item {
    id: lg
    property color c1: "#ffffff"                // плече
    property color c2: "#ff5fa8"                // блискавка
    property color c3: Qt.lighter(c2, 1.45)
    property bool interactive: true
    property bool shown: true                   // з'явився — зіграв
    implicitWidth: 96; implicitHeight: 96
    readonly property real k: Math.min(width, height) / 100

    property real arm: 1                        // 0..1 — ліве плече
    property real bolt: 1                       // 0..1 — політ блискавки
    property real hit: 1                        // 0..1 — хвиля від удару
    property real glint: 1
    function play() { intro.restart() }
    onShownChanged: if (shown) play()
    Component.onCompleted: if (shown) play()

    SequentialAnimation {
        id: intro
        PropertyAction { target: lg; property: "arm"; value: 0 }
        PropertyAction { target: lg; property: "bolt"; value: 0 }
        PropertyAction { target: lg; property: "hit"; value: 0 }
        PropertyAction { target: lg; property: "glint"; value: 0 }
        PauseAnimation { duration: 140 }
        NumberAnimation { target: lg; property: "arm"; to: 1; duration: 520; easing.type: Easing.OutQuint }
        NumberAnimation { target: lg; property: "bolt"; to: 1; duration: 170; easing.type: Easing.InQuad }
        ParallelAnimation {
            NumberAnimation { target: lg; property: "hit"; to: 1; duration: 760; easing.type: Easing.OutCubic }
            SequentialAnimation { PauseAnimation { duration: 260 } NumberAnimation { target: lg; property: "glint"; to: 1; duration: 620; easing.type: Easing.InOutQuad } }
        }
    }
    NumberAnimation { id: glintA; target: lg; property: "glint"; from: 0; to: 1; duration: 620; easing.type: Easing.InOutQuad }

    Rectangle {                                 // кільце від удару
        anchors.centerIn: parent
        width: lg.width * (0.5 + 0.85 * lg.hit); height: width; radius: width / 2
        color: "transparent"; border.width: Math.max(1, 3 * lg.k * (1 - lg.hit)); border.color: lg.c2
        visible: lg.hit > 0 && lg.hit < 1; opacity: (1 - lg.hit) * 0.8
    }
    Repeater {                                  // іскри
        model: 10
        Rectangle {
            required property int index
            readonly property real a: index * 0.6283 + (index % 3) * 0.21
            readonly property real d: lg.width * (0.20 + (0.34 + 0.05 * (index % 4)) * lg.hit)
            visible: lg.hit > 0 && lg.hit < 1
            width: lg.k * (index % 2 ? 9 : 6) * (1 - lg.hit) + 1; height: Math.max(1, lg.k * 2); radius: height / 2
            x: lg.width / 2 + Math.cos(a) * d - width / 2; y: lg.height / 2 + Math.sin(a) * d - height / 2
            rotation: a * 57.2958; color: index % 2 ? lg.c3 : lg.c1; opacity: 1 - lg.hit * lg.hit
        }
    }
    Item {                                      // саме лого — у полі 100×100
        id: art
        width: 100; height: 100
        x: (lg.width - 100 * lg.k) / 2; y: (lg.height - 100 * lg.k) / 2
        readonly property real shake: lg.hit > 0 && lg.hit < 0.5 ? (0.5 - lg.hit) * 7 * Math.sin(lg.hit * 60) : 0
        transform: [ Scale { xScale: lg.k; yScale: lg.k }, Translate { y: art.shake * lg.k } ]
        Item {
            width: 100; height: 14 + 76 * lg.arm; clip: lg.arm < 1
            Shape {
                width: 100; height: 100; preferredRendererType: Shape.CurveRenderer
                opacity: Math.min(1, lg.arm * 2)
                ShapePath {
                    fillColor: lg.c1; strokeColor: lg.c1; strokeWidth: 3; joinStyle: ShapePath.RoundJoin
                    PathSvg { path: "M6 16 L29 16 L42.65 47.2 L36.2 58.6 Q34.6 61.5 37.8 61.5 L48.1 61.5 L39.9 83.7 Z" }
                }
            }
        }
        Shape {
            width: 100; height: 100; preferredRendererType: Shape.CurveRenderer
            visible: lg.bolt > 0
            opacity: Math.min(1, lg.bolt * 1.6)
            transform: [ Scale { origin.x: 50; origin.y: 94; yScale: 1 + 0.5 * (1 - lg.bolt) }, Translate { x: 34 * (1 - lg.bolt); y: -62 * (1 - lg.bolt) } ]
            ShapePath {
                strokeColor: lg.c2; strokeWidth: 3; joinStyle: ShapePath.RoundJoin
                fillGradient: LinearGradient {
                    x1: 94; y1: 6; x2: 38; y2: 96
                    GradientStop { position: 0; color: lg.c3 }
                    GradientStop { position: Math.max(0.01, Math.min(0.97, lg.glint - 0.14)); color: Qt.tint(lg.c3, Qt.rgba(lg.c2.r, lg.c2.g, lg.c2.b, lg.glint)) }
                    GradientStop { position: Math.max(0.02, Math.min(0.98, lg.glint)); color: lg.glint > 0 && lg.glint < 1 ? "#ffffff" : lg.c2 }
                    GradientStop { position: 1; color: lg.c2 }
                }
                PathSvg { path: "M70 10 L94 10 L70 46 L84 46 L42 94 L56 56 L44 56 Z" }
            }
        }
    }
    MouseArea {
        anchors.fill: parent; enabled: lg.interactive; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onEntered: if (!intro.running) glintA.restart()
        onClicked: lg.play()
    }
}
