import QtQuick

// Хвилястий прогрес-бар плеєра: хвиля "біжить", поки грає музика, і розпрямляється на паузі.
// Перемотка: під час тягнення бігунок рухається лише візуально, а позиція відправляється плеєру,
// коли відпускаєш (раніше — на кожен рух миші, що смикало звук і засипало D-Bus).
Item {
    id: w

    required property var theme
    property real progress: 0       // 0..1
    property bool playing: false
    property bool active: true      // false, коли панель закрита (зупиняє анімацію)
    property bool seekable: true
    property real amplitude: playing ? 3.2 : 0

    property bool dragging: false
    property real dragFrac: 0
    readonly property real shownProgress: (dragging || holdTimer.running) ? dragFrac : progress

    signal seek(real fraction)

    height: 24

    Behavior on amplitude { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }

    // після відпускання ще мить показуємо нову позицію, поки плеєр її застосує (без «стрибка» назад)
    Timer { id: holdTimer; interval: 400 }

    Surf {
        anchors.fill: parent; kind: 2; r: 0; live: w.active; run: w.playing || w.amplitude > 0.05
        value: Math.max(0, Math.min(1, w.shownProgress)); instant: w.dragging; amp: w.amplitude; ink: w.theme.text; base: "transparent"
    }

    MouseArea {
        anchors.fill: parent
        enabled: w.seekable
        preventStealing: true
        cursorShape: w.seekable ? Qt.PointingHandCursor : Qt.ArrowCursor

        function frac(mx) { return Math.max(0, Math.min(1, (mx - 3) / Math.max(1, width - 8))) }

        onPressed: (m) => { w.dragging = true; w.dragFrac = frac(m.x) }
        onPositionChanged: (m) => { if (pressed && w.dragging) w.dragFrac = frac(m.x) }
        onReleased: (m) => {
            if (!w.dragging) return
            w.dragFrac = frac(m.x)
            w.dragging = false
            holdTimer.restart()
            w.seek(w.dragFrac)
        }
        onCanceled: w.dragging = false
    }
}
