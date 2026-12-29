import QtQuick
// Повзунок: іконка (клік), смуга, відсоток. value 0..1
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
    implicitHeight: 40
    readonly property real r: Math.max(0, Math.min(1, shown))
    Round { id: ib; size: 38; anchors.verticalCenter: parent.verticalCenter; icon: t.icon; danger: t.muted; onClicked: t.iconClicked() }
    Item {
        id: track
        anchors.left: ib.right; anchors.leftMargin: 12
        anchors.right: pct.left; anchors.rightMargin: 6
        height: parent.height
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 12; radius: 6; color: S.card; Glass { rim: 0.35; lens: 3 } }
        Rectangle {
            id: fill
            anchors.verticalCenter: parent.verticalCenter; height: 12; radius: 6
            width: knob.x + knob.width; color: t.muted ? S.sub : S.accent; Glass { rim: 0.7; lens: 3 }
        }
        Rectangle {
            id: knob
            anchors.verticalCenter: parent.verticalCenter
            x: t.r * (track.width - width)
            Behavior on x { enabled: !t.drag; NumberAnimation { duration: S.fast; easing.type: Easing.OutQuint } }
            width: 22; height: 22; radius: 11; color: "#ffffff"; Glass { rim: 1; lens: 5; glow: S.a(S.accent, 0.6) }
            scale: tma.pressed ? 1.15 : tma.containsMouse ? 1.08 : 1
            Behavior on scale { NumberAnimation { duration: S.fast } }
        }
        MouseArea {
            id: tma
            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            function upd(x) { t.shown = Math.max(0, Math.min(1, (x - 11) / (width - 22))); t.moved(t.shown) }
            onPressed: m => { t.drag = true; upd(m.x) }
            onPositionChanged: m => { if (pressed) upd(m.x) }
            onReleased: t.drag = false
            onCanceled: t.drag = false
            onWheel: w => { t.shown = Math.max(0, Math.min(1, t.shown + (w.angleDelta.y > 0 ? 0.05 : -0.05))); t.moved(t.shown) }
        }
    }
    T { id: pct; anchors.right: parent.right; width: 42; height: parent.height; horizontalAlignment: Text.AlignRight; text: Math.round(t.shown * 100) + "%"; font.weight: Font.DemiBold }
}
