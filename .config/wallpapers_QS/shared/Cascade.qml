import QtQuick

// Поява вмісту «хвилею»: елементи по черзі підпливають на місце. Лише зсув і прозорість — розкладка не міняється.
//   Cascade { id: cs }   →   cs.run(стовпчик, крок мс, зсув px)
QtObject {
    id: q
    property Component c: Component {
        Translate {
            id: t
            property Item it
            property int delay: 0
            property real from: 16
            property real end: 1               // прозорість, яку елемент мав до появи
            y: from
            property var a: SequentialAnimation {
                running: true
                PropertyAction { target: t.it; property: "opacity"; value: 0 }
                PauseAnimation { duration: t.delay }
                ParallelAnimation {
                    NumberAnimation { target: t; property: "y"; to: 0; duration: 560; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
                    NumberAnimation { target: t.it; property: "opacity"; to: t.end; duration: 320; easing.type: Easing.OutQuad }
                }
            }
        }
    }
    function run(p, step, from) {
        if (!p) return
        let i = 0
        for (const it of p.children) {
            if (!it.visible || it.height <= 0) continue
            const old = it.transform.length ? it.transform[0] : null
            if (old && old.end === undefined) continue                     // свій transform — не чіпаємо
            it.transform = [c.createObject(it, { it: it, delay: Math.min(i++, 12) * (step || 30), from: from === undefined ? 16 : from, end: old ? old.end : it.opacity })]
            if (old) old.destroy()
        }
    }
}
