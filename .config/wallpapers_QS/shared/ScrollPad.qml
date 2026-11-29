import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Смуга прокрутки, за яку можна тягнути (швидко гортати довгі списки й налаштування).
//    ScrollPad { flick: list; accent: tc.accent }      — кладеться ПОРУЧ із Flickable / ListView (сусід, не дитина)
//  Тягни повзунок — список їде; клік по доріжці — сторінка вгору / вниз; при наведенні смуга ширшає.
// ═══════════════════════════════════════════════════════════════════
Item {
    id: sp
    property Flickable flick
    property color color: "#ffffff"
    property color accent: "#8cc8ff"

    anchors.right: flick ? flick.right : undefined
    anchors.top: flick ? flick.top : undefined
    anchors.bottom: flick ? flick.bottom : undefined
    anchors.rightMargin: -width      // ПРАВОРУЧ від списку, у звільненому проміжку — на вміст не налазить
    width: 14
    z: 60
    readonly property real total: flick ? Math.max(1, flick.contentHeight) : 1
    readonly property real view: flick ? flick.height : 1
    readonly property bool needed: flick && total > view + 4
    visible: needed
    // ховається, коли не гортаєш: з'являється під час прокрутки / наведення і гасне через ~1 с
    property bool recent: false
    Timer { id: hideT; interval: 1100; onTriggered: sp.recent = false }
    Connections {
        target: sp.flick
        function onContentYChanged() { sp.recent = true; hideT.restart() }
    }
    opacity: ma.containsMouse || ma.pressed || recent ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

    readonly property bool wide: ma.containsMouse || ma.pressed
    readonly property real thumbH: Math.max(32, height * view / total)
    readonly property real range: Math.max(1, total - view)
    readonly property real pos: flick ? (flick.contentY - flick.originY) / range : 0

    Rectangle {          // доріжка
        anchors.right: parent.right; anchors.rightMargin: 3
        anchors.top: parent.top; anchors.bottom: parent.bottom
        anchors.topMargin: 4; anchors.bottomMargin: 4
        width: sp.wide ? 8 : 4; radius: width / 2
        color: Qt.rgba(sp.color.r, sp.color.g, sp.color.b, sp.wide ? 0.10 : 0.0)
        Behavior on width { NumberAnimation { duration: 140 } }

        Rectangle {      // повзунок
            id: thumb
            width: parent.width; radius: width / 2
            height: Math.min(parent.height, sp.thumbH)
            y: Math.max(0, Math.min(parent.height - height, sp.pos * (parent.height - height)))
            color: sp.wide ? sp.accent : Qt.rgba(sp.color.r, sp.color.g, sp.color.b, 0.35)
            Behavior on color { ColorAnimation { duration: 140 } }
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        property real grab: -1
        function scrollTo(frac) {
            if (!sp.flick) return
            sp.flick.contentY = sp.flick.originY + Math.max(0, Math.min(1, frac)) * sp.range
        }
        onPressed: (m) => {
            const tr = thumb.parent
            const ty = thumb.y + tr.y
            if (m.y >= ty && m.y <= ty + thumb.height) grab = m.y - ty                 // схопили повзунок
            else {                                                                       // клік по доріжці — сторінка
                grab = -1
                const page = sp.view / sp.range
                scrollTo(sp.pos + (m.y < ty ? -page : page))
            }
        }
        onPositionChanged: (m) => {
            if (!pressed || grab < 0) return
            const tr = thumb.parent
            scrollTo((m.y - tr.y - grab) / Math.max(1, tr.height - thumb.height))
        }
        onReleased: grab = -1
        onWheel: (w) => { if (sp.flick) sp.flick.flick(0, w.angleDelta.y * 6) }
    }
}
