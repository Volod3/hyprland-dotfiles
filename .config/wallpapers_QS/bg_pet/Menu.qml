import QtQuick

Card {
    id: m
    property var items: []
    property bool open: false
    property int hot: -1
    signal picked(var it)
    beside: true; width: 214; height: list.height + 12
    visible: opacity > 0; opacity: open ? 1 : 0; scale: open ? 1 : 0.92; transformOrigin: Item.BottomLeft
    Behavior on opacity { NumberAnimation { duration: 130 } }
    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    Rectangle { visible: m.hot >= 0; x: 6; width: m.width - 12; height: 32; radius: 11; color: Qt.alpha(Skin.c1, 0.2); y: 6 + Math.max(0, m.hot) * 32; Behavior on y { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } } }
    Column {
        id: list; x: 6; y: 6; width: m.width - 12
        Repeater {
            model: m.items
            Item {
                id: r
                required property var modelData
                required property int index
                width: list.width; height: 32
                Text { x: 10; width: 20; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignHCenter; text: r.modelData.icon || ""; color: Skin.c1; font { family: "JetBrainsMono Nerd Font"; pixelSize: 15 } }
                Text { x: 40; width: r.width - 48; anchors.verticalCenter: parent.verticalCenter; text: Tr.t(r.modelData.text || ""); elide: Text.ElideRight; color: "#eef2ff"; font { family: Skin.sans; pixelSize: Skin.px(13) } }
                MouseArea { anchors.fill: parent; enabled: m.open; hoverEnabled: true; onEntered: m.hot = r.index; onExited: if (m.hot === r.index) m.hot = -1; onClicked: { m.open = false; m.picked(r.modelData) } }
            }
        }
    }
}
