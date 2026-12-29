import QtQuick
// Повзунок із поділок: іконка (клік), шкала, відсоток. value 0..1
Item {
    id: t
    property string icon: ""
    property bool muted: false
    property real value: 0
    property real shown: value
    property bool drag: false
    signal moved(real v)
    signal iconClicked()
    onValueChanged: if (!drag) shown = value
    implicitHeight: 36
    readonly property int n: 34
    Round { id: ib; size: 36; icon: t.icon; danger: t.muted; onClicked: t.iconClicked() }
    Item {
        id: track
        anchors.left: ib.right; anchors.leftMargin: 14
        anchors.right: pct.left; anchors.rightMargin: 8
        height: parent.height
        Repeater {
            model: t.n
            Rectangle {
                required property int index
                readonly property bool lit: index < Math.round(Math.min(1, t.shown) * t.n)
                x: index * (track.width - 3) / (t.n - 1)
                anchors.verticalCenter: parent.verticalCenter
                width: 3; radius: 1.5
                height: lit ? 18 : 8
                color: lit ? (t.muted ? S.sub : S.accent) : S.line
                Behavior on height { NumberAnimation { duration: S.fast } }
            }
        }
        MouseArea {
            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            function upd(x) { t.shown = Math.max(0, Math.min(1, x / width)); t.moved(t.shown) }
            onPressed: m => { t.drag = true; upd(m.x) }
            onPositionChanged: m => { if (pressed) upd(m.x) }
            onReleased: t.drag = false
            onCanceled: t.drag = false
            onWheel: w => { t.shown = Math.max(0, Math.min(1, t.shown + (w.angleDelta.y > 0 ? 0.05 : -0.05))); t.moved(t.shown) }
        }
    }
    Dot { id: pct; anchors.right: parent.right; width: 36; height: parent.height; horizontalAlignment: Text.AlignRight; text: Math.round(t.shown * 100); font.pixelSize: 19 }
}
