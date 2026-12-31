import QtQuick

Item {
    id: s

    required property var theme
    property string icon: ""
    property real value: 0
    property real minValue: 0
    property real maxValue: 1.0
    property bool percentOfRange: false
    property bool dragging: false
    property real dragValue: 0
    readonly property real range: Math.max(1e-9, maxValue - minValue)
    readonly property real shown: dragging ? dragValue : value
    readonly property real frac: Math.max(0, Math.min(1, (shown - minValue) / range))

    signal moved(real v)

    height: 38

    function clampV(v) { return Math.max(minValue, Math.min(maxValue, v)) }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: s.theme.track
    }

    Rectangle {
        id: fill
        height: parent.height
        radius: height / 2
        width: Math.max(height, parent.width * s.frac)
        color: s.theme.accent
        Behavior on width { enabled: !s.dragging; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    }

    Text {
        x: 14
        anchors.verticalCenter: parent.verticalCenter
        text: s.icon
        font.family: s.theme.iconFont
        font.pixelSize: 15
        color: s.theme.onAccent
    }

    Text {
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        text: Math.round((s.percentOfRange ? s.frac : s.shown) * 100) + "%"
        font.family: s.theme.textFont
        font.pixelSize: 12
        font.bold: true
        color: fill.width > s.width - 56 ? s.theme.onAccent : s.theme.text
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        preventStealing: true

        property real wheelAcc: 0

        function setFrom(x) {
            s.dragValue = s.minValue + Math.max(0, Math.min(1, x / width)) * s.range
            s.moved(s.dragValue)
        }

        onPressed: (m) => { s.dragging = true; setFrom(m.x) }
        onPositionChanged: (m) => { if (pressed) setFrom(m.x) }
        onReleased: s.dragging = false
        onCanceled: s.dragging = false

        onWheel: (w) => {
            const d = w.angleDelta.y
            if (d === 0) return
            wheelAcc += d
            const steps = wheelAcc > 0 ? Math.floor(wheelAcc / 120) : Math.ceil(wheelAcc / 120)
            if (steps === 0) return
            wheelAcc -= steps * 120
            s.moved(s.clampV(s.value + steps * 0.05 * s.range))
        }
    }
}
