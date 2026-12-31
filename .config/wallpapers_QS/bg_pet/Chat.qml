import QtQuick

Card {
    id: c
    property bool open: false
    property string name: ""
    signal sent(string text)
    width: 300; height: 42; radius: 21
    visible: open
    onOpenChanged: if (open) { field.text = ""; field.forceActiveFocus() }
    TextInput {
        id: field
        anchors { left: parent.left; right: send.left; leftMargin: 18; rightMargin: 8; verticalCenter: parent.verticalCenter }
        clip: true; color: "#f2f5ff"; selectionColor: Qt.alpha(Skin.c1, 0.5); font { family: Skin.sans; pixelSize: Skin.px(14) }
        onAccepted: { const t = text.trim(); if (t.length) c.sent(t); else c.open = false }
        Keys.onEscapePressed: c.open = false
        Text { visible: !field.text.length; anchors.verticalCenter: parent.verticalCenter; width: parent.width; elide: Text.ElideRight; text: Tr.t("Напиши мені щось…"); color: "#8b95b5"; font: field.font }
    }
    Text { id: send; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } text: "󰒊"; color: Skin.c1; font { family: "JetBrainsMono Nerd Font"; pixelSize: 18 } MouseArea { anchors { fill: parent; margins: -8 } onClicked: field.accepted() } }
}
