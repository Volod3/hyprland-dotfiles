import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Effects

// Тема «Неон Сіті»: неонова вивіска. Клік — вимкнути й увімкнути · коліщатко — інший напис · грає музика — трубки дихають у такт і пишуть пісню.
// Помилка чи майже порожня батарея — вивіска іскрить. Свій напис: Win+I → Теми.
Scope {
    id: ns
    property bool on: true
    property int idx: 0
    property real lamp: 1                       // 0…1 — яскравість трубок
    readonly property var words: [String(S.user["fx.sign"] || "").trim() || "Неон Сіті", "Відчинено 24/7", "Локшина", "Сьогодні не спимо"]
    readonly property string song: Stat.player && Stat.player.isPlaying ? Stat.player.trackTitle || "" : ""
    readonly property string words0: song || words[idx]
    FileView { id: mem; path: S.home + "/.cache/nshell-sign"; blockLoading: true; printErrors: false }
    Component.onCompleted: { idx = Math.max(0, Math.min(3, Number(mem.text()) || 0)); start.restart() }
    readonly property real beat: Stat.wave.length ? Math.min(1, (Stat.wave[0] + Stat.wave[1] + Stat.wave[2]) / 210) : 0
    SequentialAnimation { id: start
        PropertyAction { target: ns; property: "lamp"; value: 0.05 } PauseAnimation { duration: 120 } PropertyAction { target: ns; property: "lamp"; value: 0.8 } PauseAnimation { duration: 50 }
        PropertyAction { target: ns; property: "lamp"; value: 0.1 } PauseAnimation { duration: 180 } PropertyAction { target: ns; property: "lamp"; value: 0.9 } PauseAnimation { duration: 40 }
        PropertyAction { target: ns; property: "lamp"; value: 0.35 } NumberAnimation { target: ns; property: "lamp"; to: 1; duration: 420 } }
    SequentialAnimation { id: zap; loops: 3
        PropertyAction { target: ns; property: "lamp"; value: 0.15 } PauseAnimation { duration: 60 } PropertyAction { target: ns; property: "lamp"; value: 1 } PauseAnimation { duration: 90 }
        PropertyAction { target: ns; property: "lamp"; value: 0.4 } PauseAnimation { duration: 40 } PropertyAction { target: ns; property: "lamp"; value: 1 } PauseAnimation { duration: 130 } }
    NumberAnimation { id: off; target: ns; property: "lamp"; to: 0; duration: 160 }
    function toggle() { on = !on; if (on) { Sh.tool(["sfx", "toy"]); start.restart() } else { Sh.tool(["sfx", "toy2"]); start.stop(); off.restart() } }
    Connections { target: Sh; function onFx(ev) { if (!ns.on) return; if (ev === "error" || ev === "critical") zap.restart(); else if (ev === "theme" || ev === "unlock" || ev === "plug") start.restart() } }
    Timer { interval: 47000; repeat: true; running: ns.on && win.live; onTriggered: if (Math.random() < 0.6) { zap.loops = 1; zap.restart(); zap.loops = 3 } }      // зрідка блимне, як справжня
    Toy {
        id: win; key: "toy-neon"; w: 400; h: 190
        Item {
            id: tubes; anchors.fill: parent; visible: false; layer.enabled: true
            Rectangle { x: 22; y: 22; width: 356; height: 128; radius: 26; color: "transparent"; border.width: 3.5; border.color: S.accent }
            Rectangle { x: 31; y: 31; width: 338; height: 110; radius: 19; color: "transparent"; border.width: 1.5; border.color: S.accent2; opacity: 0.8 }
            Text { id: tx; anchors.horizontalCenter: parent.horizontalCenter; y: 40; width: 318; height: 60; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: ns.words0; textFormat: Text.PlainText
                   color: "#ffc9f4"; font.family: "Comfortaa"; font.weight: Font.DemiBold; font.pixelSize: 44; minimumPixelSize: 17; fontSizeMode: Text.Fit; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
            Text { anchors.horizontalCenter: parent.horizontalCenter; y: 104; text: ns.song ? "♪ " + (Stat.player.trackArtist || "").slice(0, 30) + " ♪" : "營業中 · OPEN"; textFormat: Text.PlainText; color: "#c6faff"; font.family: "Comfortaa"; font.weight: Font.Bold; font.pixelSize: 17 }
        }
        Rectangle { x: 22; y: 22; width: 356; height: 128; radius: 26; color: "#a00c0618" }
        Repeater { model: 2; Rectangle { required property int index; x: index ? 300 : 98; y: 0; width: 2; height: 24; color: "#4a3b63" } }
        MultiEffect { source: tubes; anchors.fill: tubes; visible: ns.lamp > 0.02; opacity: Math.min(1, ns.lamp * (0.80 + 0.35 * ns.beat)); autoPaddingEnabled: false; blurEnabled: true; blur: 1; blurMax: 40; brightness: 0.25; saturation: 0.5 }
        MultiEffect { source: tubes; anchors.fill: tubes; opacity: 0.16 + 0.84 * ns.lamp; saturation: ns.lamp < 0.05 ? -0.85 : 0; brightness: ns.lamp < 0.05 ? -0.35 : 0.08 + 0.12 * ns.beat }
        MouseArea { id: ma; x: 22; y: 22; width: 356; height: 128; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ns.toggle()
                    property real acc: 0
                    onWheel: w => { acc += w.angleDelta.y; if (Math.abs(acc) < 110) return; ns.idx = (ns.idx + (acc > 0 ? 3 : 1)) % 4; acc = 0; mem.setText(String(ns.idx)); if (ns.on) { zap.loops = 1; zap.restart() } } }
        T { anchors.horizontalCenter: parent.horizontalCenter; y: 158; text: ns.song ? "клік — вимкнути вивіску" : "клік — вимкнути, коліщатко — інший напис"; style: Text.Outline; styleColor: "#90000000"; font.pixelSize: 11; opacity: ma.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 220 } } }
    }
}
