import QtQuick
// рядок меню
Item {
    id: m
    property string icon: ""
    property string image: ""
    property string text: ""
    property string hint: ""
    property bool sep: false
    property bool off: false
    property bool on: false
    property bool sel: false
    signal clicked()
    signal entered()
    width: parent ? parent.width : 200
    height: sep ? 11 : 38
    Rectangle { visible: m.sep; anchors.centerIn: parent; width: parent.width - 20; height: 1; color: S.line }
    Rectangle {
        visible: !m.sep; anchors.fill: parent; radius: 12
        color: "transparent"
        readonly property bool hot: (ma.containsMouse || m.sel) && !m.off
        scale: ma.pressed ? 0.97 : 1
        Behavior on scale { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.003 } }
        id: rw
        Rectangle {
            anchors.fill: parent; radius: 12; color: S.cardHi; opacity: rw.hot ? 1 : 0; visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: rw.hot ? 110 : 260 } }
            Glass { rim: 0.42; lens: 5 }
        }
        Image { visible: m.image !== ""; x: 12; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; source: m.image; sourceSize: Qt.size(32, 32) }
        Ic { visible: m.icon !== ""; x: 10; width: 20; height: parent.height; text: m.icon; color: m.off ? S.sub : S.text; scale: rw.hot ? 1.16 : 1; Behavior on scale { SpringAnimation { spring: 5; damping: 0.24; epsilon: 0.004 } } }
        T { x: m.icon !== "" || m.image !== "" ? 42 : 12; height: parent.height; width: parent.width - x - hintT.width - 24; text: m.text; color: m.off ? S.sub : S.text }
        Text { id: hintT; anchors.right: parent.right; anchors.rightMargin: 12; height: parent.height; text: m.hint; color: S.sub; font.family: S.sans; font.pixelSize: S.px(12); verticalAlignment: Text.AlignVCenter }
        Rectangle { visible: m.on; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: S.red }
        MouseArea { id: ma; anchors.fill: parent; enabled: !m.off && !m.sep; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: m.clicked(); onEntered: m.entered() }
    }
}
