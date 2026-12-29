import QtQuick

// Заголовок секції: іконка + назва + лінія.
Item {
    property string title: ""
    property string icon: ""
    property string note: ""

    implicitHeight: 28
    width: parent ? parent.width : 0

    Text {
        id: iconText
        visible: icon !== ""
        text: icon
        color: Theme.accent
        font.family: Theme.icon
        font.pixelSize: Theme.px(13)
        width: 16                               // однакова ширина значка — заголовки розділів рівні
        horizontalAlignment: Text.AlignHCenter
        anchors.left: parent.left; anchors.leftMargin: 4
        anchors.verticalCenter: parent.verticalCenter
    }

    Text {
        id: titleText
        text: title
        color: Theme.textDim
        font.family: Theme.mono
        font.pixelSize: Theme.px(13)
        font.weight: Font.DemiBold
        anchors.left: iconText.visible ? iconText.right : parent.left
        anchors.leftMargin: iconText.visible ? 8 : 0
        anchors.verticalCenter: parent.verticalCenter
    }

    Text {
        visible: note !== ""
        text: note
        color: Theme.textMute
        font.family: Theme.mono
        font.pixelSize: Theme.px(11)
        anchors.left: titleText.right
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
    }
}
