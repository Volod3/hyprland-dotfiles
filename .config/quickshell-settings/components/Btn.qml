import QtQuick

// Кнопка: скляна «пігулка», м'яке підсвічування при наведенні.
Item {
    id: btn

    property string text: ""
    property string icon: ""
    property bool accent: false
    property bool danger: false
    property bool enabled: true
    property int padH: 16
    property int minW: 0

    signal clicked()

    implicitHeight: 36
    implicitWidth: Math.max(minW, row.implicitWidth + padH * 2)
    opacity: enabled ? 1.0 : 0.45
    Behavior on opacity { NumberAnimation { duration: 160 } }

    readonly property color base: btn.danger ? Theme.danger : btn.accent ? Theme.accent : Theme.text
    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.a(btn.base, btn.accent ? (ma.containsMouse ? 1 : 0.86) : btn.danger ? (ma.containsMouse ? 0.26 : 0.16) : (ma.containsMouse ? 0.15 : 0.08))
        scale: ma.pressed ? 0.94 : ma.containsMouse ? 1.03 : 1
        Behavior on color { ColorAnimation { duration: 160 } }
        Behavior on scale { SpringAnimation { spring: 5; damping: 0.26; epsilon: 0.003 } }
        Glass { rim: 0.4; lens: 5 }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 8

            Glyph {
                visible: btn.icon !== ""
                text: btn.icon
                
                font.pixelSize: Theme.px(14)
                color: btn.accent ? Theme.bg0 : (btn.danger ? Theme.danger : Theme.accent)
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: btn.text
                font.family: Theme.mono
                font.pixelSize: Theme.px(12)
                font.weight: Font.DemiBold
                color: btn.accent ? Theme.bg0 : (btn.danger ? Theme.danger : Theme.text)
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        enabled: btn.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }
}
