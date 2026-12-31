import QtQuick

// Бульбашка зі словами.
Card {
    id: b
    property bool shown: false
    function show(t, ms) { text.text = t; shown = t.length > 0; if (ms) { hide.interval = ms; hide.restart() } else hide.stop(); if (!ms) { hide.interval = Math.max(3200, t.length * 85); hide.restart() } }
    width: Math.min(340, text.implicitWidth + 28); height: text.height + 20
    visible: opacity > 0; opacity: shown ? 1 : 0; scale: shown ? 1 : 0.85; transformOrigin: Item.Bottom
    Behavior on opacity { NumberAnimation { duration: 160 } }
    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
    Timer { id: hide; onTriggered: b.shown = false }
    Text { id: text; x: 14; y: 10; width: Math.min(implicitWidth, 312); wrapMode: Text.Wrap; textFormat: Text.PlainText; maximumLineCount: 12; elide: Text.ElideRight; color: "#f2f5ff"; font { family: Skin.sans; pixelSize: Skin.px(14) } }
}
