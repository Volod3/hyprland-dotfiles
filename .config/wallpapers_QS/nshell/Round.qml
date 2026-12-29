import QtQuick
// кругла кнопка з іконкою
Rectangle {
    id: b
    property string icon: ""
    property bool on: false
    property bool danger: false
    property int size: 40
    signal clicked(var mouse)
    width: size; height: size; radius: size / 2
    color: on ? S.accent : ma.containsMouse ? S.cardHi : S.card
    Behavior on color { ColorAnimation { duration: S.fast } }
    scale: ma.pressed ? 0.9 : ma.containsMouse ? 1.04 : 1
    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
    Glass { rim: b.on ? 0.8 : 0.34; lens: 4 }
    Ic { anchors.centerIn: parent; text: b.icon; font.pixelSize: b.size * 0.42; color: b.on ? S.onAccent : b.danger ? S.warn : S.text }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: m => b.clicked(m) }
}
