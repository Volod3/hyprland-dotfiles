import Quickshell
import Quickshell.Io
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Ручка для перетягування вікна Quickshell (смужка вгорі по центру, як на телефонах).
//    DragHandle { win: win; key: "clipboard"; defX: ...; defY: ... }
//  Вікно має бути прив'язане anchors { top: true; left: true } — ручка рухає його margins.
//  Положення запам'ятовується (~/.cache/qs-winpos-<key>.json); подвійний клік — на місце за замовчуванням.
// ═══════════════════════════════════════════════════════════════════
Item {
    id: h
    property var win                       // PanelWindow
    property string key: "window"
    property real defX: 0                  // позиція за замовчуванням (лівий верхній кут вікна)
    property real defY: 0
    property color color: "#ffffff"
    property color accent: "#8cc8ff"
    readonly property real sw: win && win.screen ? win.screen.width : 1920
    readonly property real sh: win && win.screen ? win.screen.height : 1080

    width: 140; height: 22
    anchors.horizontalCenter: parent.horizontalCenter
    y: 3
    z: 50

    property real posX: defX
    property real posY: defY
    property bool loaded: false

    function clampX(x) { return Math.max(0, Math.min(sw - (win ? win.implicitWidth : 0), x)) }
    function clampY(y) { return Math.max(0, Math.min(sh - (win ? win.implicitHeight : 0), y)) }
    function apply() { if (win) { win.margins.left = Math.round(posX); win.margins.top = Math.round(posY) } }
    onPosXChanged: apply()
    onPosYChanged: apply()
    onWinChanged: apply()
    onDefXChanged: if (!stored) { posX = defX; apply() }
    onDefYChanged: if (!stored) { posY = defY; apply() }
    property bool stored: false

    FileView {
        id: fv
        path: Quickshell.env("HOME") + "/.cache/qs-winpos-" + h.key + ".json"
        printErrors: false                 // файлу ще немає (вікно не пересували) — це нормально
        onLoaded: {
            try {
                const p = JSON.parse(text())
                if (p && p.x !== undefined) { h.stored = true; h.posX = h.clampX(p.x); h.posY = h.clampY(p.y) }
            } catch (e) {}
        }
    }
    function save() { h.stored = true; fv.setText(JSON.stringify({ x: Math.round(posX), y: Math.round(posY) })) }
    function reset() { h.stored = false; posX = defX; posY = defY; fv.setText("{}") }

    // сама «пігулка»
    Rectangle {
        anchors.centerIn: parent
        width: ma.containsMouse || ma.pressed ? 56 : 40
        height: 5; radius: 3
        color: ma.containsMouse || ma.pressed ? h.accent : Qt.rgba(h.color.r, h.color.g, h.color.b, 0.28)
        Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 160 } }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property real px: 0
        property real py: 0
        property real tx: 0
        property real ty: 0
        onPressed: (m) => { px = m.x; py = m.y; tx = h.posX; ty = h.posY }
        onPositionChanged: (m) => {
            if (!pressed) return
            // зсув від точки натискання; вікно вже посунуто на (pos - старт) — вирівнюємо на це
            tx = h.clampX(h.posX + (m.x - px))
            ty = h.clampY(h.posY + (m.y - py))
            if (!thr.running) thr.start()
        }
        onReleased: { h.posX = tx; h.posY = ty; h.save() }
        onDoubleClicked: h.reset()
        // не частіше ніж раз на кадр — щоб композитор встиг посунути вікно і не було «тремтіння»
        Timer { id: thr; interval: Math.max(4, Math.round(1000 / Math.max(30, h.Screen.refreshRate || 60))); onTriggered: { h.posX = ma.tx; h.posY = ma.ty } }
    }
}
