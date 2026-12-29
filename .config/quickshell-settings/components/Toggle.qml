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
            width: ma.pressed ? 26 : 22
            height: 22
            radius: 11
            y: 3
            x: sw.checked ? parent.width - width - 3 : 3
            color: sw.checked ? Theme.bg0 : Theme.text
            opacity: sw.checked ? 1 : 0.82
            Behavior on x { NumberAnimation { duration: 280; easing.type: Easing.OutQuint } }
            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }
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
