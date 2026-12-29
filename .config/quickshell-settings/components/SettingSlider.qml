import QtQuick

// Повзунок у стилі «Азур»: підпис, значення, градієнтна смуга.
// `value` лишається прив'язкою до моделі (bindings не рвуться),
// під час перетягування показується локальне `shown`, а назовні йде moved().
Item {
    id: root

    property string label: ""
    property string hint: ""
    property real from: 0
    property real to: 10
    property real step: 1
    property real value: 0
    property real shown: 0
    property int decimals: 0
    property string suffix: ""
    property string zeroText: ""          // підпис замість 0 (напр. «ніколи»)
    property bool enabled: true

    signal moved(real v)
    signal released()

    property bool dragging: false

    implicitHeight: hint !== "" ? 64 : 50

    onValueChanged: if (!dragging) shown = value
    Component.onCompleted: shown = value

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }

    function quantize(v) {
        var q = Math.round((v - from) / step) * step + from;
        return clamp(Math.round(q * 1000) / 1000, from, to);
    }

    function ratio() {
        return to > from ? (shown - from) / (to - from) : 0;
    }

    Text { font.family: Theme.mono;
        id: labelText
        text: root.label
        color: root.enabled ? Theme.text : Theme.textMute
        font.pixelSize: Theme.px(13)                      // той самий шрифт і розмір, що й у інших підписів налаштувань
        anchors.left: parent.left
        anchors.top: parent.top
    }

    Text { font.family: Theme.mono;
        visible: root.hint !== ""
        text: root.hint
        color: Theme.textMute
        font.pixelSize: Theme.px(11)
        anchors.left: parent.left
        anchors.top: labelText.bottom
        anchors.topMargin: 2
    }

    Rectangle {
        id: chip
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: -2
        width: Math.ceil(Math.max(46, wA.advanceWidth + 18, wB.advanceWidth + 18, wZ.advanceWidth + 18))      // за найдовшим значенням: число не штовхає рамку
        height: 24
        radius: 12
        TextMetrics { id: wA; font: valueText.font; text: root.from.toFixed(root.decimals) + root.suffix }
        TextMetrics { id: wB; font: valueText.font; text: root.to.toFixed(root.decimals) + root.suffix }
        TextMetrics { id: wZ; font: valueText.font; text: root.zeroText }
        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)

        Text {
            id: valueText
            anchors.centerIn: parent
            text: (root.zeroText.length && Math.abs(root.shown) < 1e-9) ? root.zeroText : root.shown.toFixed(root.decimals) + root.suffix
            color: Theme.accent
            font.family: Theme.mono
            font.pixelSize: Theme.px(11)
            font.weight: Font.DemiBold
        }
    }

    Item {
        id: trackArea
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        height: 20
        opacity: root.enabled ? 1 : 0.4

        readonly property real pos: Math.max(0, Math.min(1, root.ratio()))
        Rectangle {
            id: groove
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: sliderArea.containsMouse || sliderArea.pressed ? 14 : 10
            Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
            radius: height / 2
            color: Theme.a(Theme.text, 0.11)

            Rectangle {
                width: handle.x + handle.width / 2 + height / 2
                height: parent.height
                radius: height / 2
                color: Theme.accent
            }
            Glass { rim: 0.38; lens: 4 }
        }

        Rectangle {
            id: handle
            width: 20
            height: 20
            radius: 10
            x: (trackArea.width - width) * trackArea.pos
            Behavior on x { enabled: !sliderArea.pressed; NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.text
            scale: sliderArea.pressed ? 1.15 : sliderArea.containsMouse ? 1.06 : 1
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }
            Glass { rim: 0.6; lens: 4 }
        }

        MouseArea {
            id: sliderArea
            anchors.fill: parent
            anchors.margins: -6
            hoverEnabled: true
            enabled: root.enabled
            cursorShape: Qt.PointingHandCursor

            function update(mx) {
                var r = Math.max(0, Math.min(1, (mx - 6 - handle.width / 2) / (trackArea.width - handle.width)));
                var v = root.quantize(root.from + r * (root.to - root.from));
                if (v !== root.shown) {
                    root.shown = v;
                    root.moved(v);
                }
            }

            onPressed: (mouse) => { root.dragging = true; update(mouse.x); }
            onPositionChanged: (mouse) => { if (pressed) update(mouse.x); }
            onReleased: { root.dragging = false; root.released(); }
            onCanceled: root.dragging = false
            onWheel: (wheel) => {
                if (!(wheel.modifiers & Qt.ControlModifier)) { wheel.accepted = false; return }   // без Ctrl — гортати сторінку, а не міняти значення
                var v = root.quantize(root.shown + (wheel.angleDelta.y > 0 ? root.step : -root.step));
                if (v !== root.shown) {
                    root.shown = v;
                    root.moved(v);
                    root.released();
                }
            }
        }
    }
}
