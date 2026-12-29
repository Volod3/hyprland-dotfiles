import QtQuick

// Повзунок-пілюля з іконкою зліва та відсотками справа (гучність / мікрофон / яскравість / custom).
Item {
    id: s

    required property var theme
    property string icon: ""
    property real value: 0          // поточне значення, minValue..maxValue
    property real minValue: 0
    property real maxValue: 1.0
    property real step: 0           // > 0 — кілька рівнів: повзунок плавно переїжджає від рівня до рівня
    property bool percentOfRange: false   // true = відсоток від діапазону (для custom), false = value × 100 (150% гучності)
    property bool dragging: false
    property real dragValue: 0
    readonly property real range: Math.max(1e-9, maxValue - minValue)
    readonly property real shown: dragging ? snap(dragValue) : value
    readonly property real frac: Math.max(0, Math.min(1, (shown - minValue) / range))

    signal moved(real v)            // користувач змінив значення

    height: 38

    function snap(v) { return step > 0 ? clampV(minValue + Math.round((v - minValue) / step) * step) : v }
    function clampV(v) { return Math.max(minValue, Math.min(maxValue, v)) }

    property bool live: true
    readonly property int st: Skin.style
    readonly property real fillW: Math.max(height, width * frac)
    readonly property bool lightInk: st === 2                    // неон: заливки немає — значок світлий
    Surf {
        anchors.fill: parent; kind: 1; r: s.st === 4 ? 10 : s.height / 2
        value: s.frac; instant: s.dragging && s.step <= 0; base: s.theme.track; ink: s.theme.text; live: s.live
        hot: sma.containsMouse || s.dragging; at: Qt.point(sma.mouseX, sma.mouseY); seed: 3
    }
    Glass { visible: s.st === 0 || s.st === 3 || s.st === 5; r: s.height / 2; rim: 0.5; lens: 6 }
    Rectangle {                         // ручка: проступає під мишкою, а коли тягнеш — витягується
        visible: s.st !== 1 && s.st !== 4
        x: s.fillW - 13; anchors.verticalCenter: parent.verticalCenter
        width: 4; radius: 2; color: s.lightInk ? "#ffffff" : s.theme.onAccent
        Behavior on x { enabled: s.step > 0; NumberAnimation { duration: 420; easing.type: Easing.OutQuint } }
        height: s.dragging ? 20 : sma.containsMouse ? 14 : 6
        opacity: s.fillW < 64 ? 0 : s.dragging ? 0.85 : sma.containsMouse ? 0.55 : 0
        Behavior on height { NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 2 } }
        Behavior on opacity { NumberAnimation { duration: 200 } }
    }

    Glyph {
        area: s
        x: 11
        anchors.verticalCenter: parent.verticalCenter
        text: s.icon
        font.family: s.theme.iconFont
        font.pixelSize: 15
        color: s.lightInk ? "#ffffff" : s.theme.onAccent
        scale: s.dragging ? 1.18 : 1
        Behavior on scale { NumberAnimation { duration: 340; easing.type: Easing.OutBack; easing.overshoot: 2.2 } }
    }

    Rectangle {                         // Синтвейв, Nothing: відсотки поверх сегментів і крапок — на своїй підкладці
        visible: s.st === 4 || s.st === 1
        anchors.fill: pctT; anchors.leftMargin: -8; anchors.rightMargin: -7; anchors.topMargin: -3; anchors.bottomMargin: -3
        radius: s.st === 4 ? 5 : height / 2; color: s.st === 4 ? "#d0140a22" : s.onFill ? "#f4f4f4" : "#1b1b1c"
    }
    readonly property bool onFill: fillW > width - 56
    Text {
        id: pctT
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        text: Math.round((s.percentOfRange ? s.frac : s.shown) * 100) + "%"
        font.family: Skin.style === 1 ? "Doto" : Skin.style === 5 ? s.theme.textFont : Skin.head
        font.pixelSize: Skin.style === 1 ? 17 : Skin.style === 5 ? Skin.px(12) : Skin.hx(12); font.features: ({ "tnum": 1 })
        font.weight: Skin.style === 1 ? Font.Black : Font.DemiBold
        color: s.st === 4 ? s.theme.text : s.onFill && !s.lightInk ? s.theme.onAccent : s.theme.text
    }

    MouseArea {
        id: sma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        preventStealing: true           // щоб Flickable панелі не «вкрав» перетягування

        property real wheelAcc: 0

        function setFrom(x) {
            s.dragValue = s.minValue + Math.max(0, Math.min(1, x / width)) * s.range
            s.moved(s.snap(s.dragValue))
        }

        onPressed: (m) => { s.dragging = true; setFrom(m.x) }
        onPositionChanged: (m) => { if (pressed) setFrom(m.x) }
        onReleased: s.dragging = false
        onCanceled: s.dragging = false

        // Раніше: горизонтальний скрол тачпада (y = 0) ЗМЕНШУВАВ значення, а кожна дрібна подія
        // тачпада міняла його на цілі 5%. Тепер дельти накопичуються: 1 клацання коліщатка = 5%.
        onWheel: (w) => {
            if (!(w.modifiers & Qt.ControlModifier)) { w.accepted = false; return }   // без Ctrl — гортати сторінку, а не міняти значення
            const d = w.angleDelta.y
            if (d === 0) return
            wheelAcc += d
            const steps = wheelAcc > 0 ? Math.floor(wheelAcc / 120) : Math.ceil(wheelAcc / 120)
            if (steps === 0) return
            wheelAcc -= steps * 120
            s.moved(s.clampV(s.value + steps * (s.step > 0 ? s.step : 0.05 * s.range)))
        }
    }
}
