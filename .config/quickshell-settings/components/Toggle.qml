import QtQuick

// Перемикач: скляна доріжка й кулька, що трохи витягується, коли її натискають.
Item {
    id: sw

    property bool checked: false
    property bool enabled: true

    signal toggled(bool value)

    implicitWidth: 48
    implicitHeight: 28

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: sw.checked ? Theme.accent : Theme.a(Theme.text, ma.containsMouse ? 0.17 : 0.12)
        Behavior on color { ColorAnimation { duration: 220 } }
        Glass { rim: 0.42; lens: 5 }

        Rectangle {
            id: knob
            property real x1: sw.checked ? track.width - 25 - (ma.pressed ? 4 : 0) : 3
            property real x2: sw.checked ? track.width - 3 : 25 + (ma.pressed ? 4 : 0)
            Behavior on x1 { NumberAnimation { duration: sw.checked ? 420 : 200; easing.type: Easing.OutQuint } }
            Behavior on x2 { NumberAnimation { duration: sw.checked ? 200 : 420; easing.type: Easing.OutQuint } }
            width: Math.max(18, x2 - x1)
            height: 22
            radius: 11
            y: 3
            x: x1
            color: sw.checked ? Theme.bg0 : Theme.text
            opacity: sw.checked ? 1 : 0.82
            Behavior on color { ColorAnimation { duration: 220 } }
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        enabled: sw.enabled
        onClicked: sw.toggled(!sw.checked)
    }
}
