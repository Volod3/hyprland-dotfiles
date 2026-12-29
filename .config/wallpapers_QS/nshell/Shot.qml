import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Знімок екрана (Win+Shift+S / Shift+Print). Екран «завмирає» одразу — разом із відкритими меню.
//  Тягнути — область · клік — вікно під курсором · Enter / Пробіл — увесь екран · Esc / ПКМ — скасувати
//  Сам знімок, буфер обміну, звук і сповіщення — tools/shot
// ═══════════════════════════════════════════════════════════════════
Scope {
    id: root
    property bool shown: false
    property bool busy: false
    property var info: ({ file: "", windows: [], scale: 1 })
    property int serial: 0
    readonly property string ctl: S.tools + "/shot"

    function start(mode) {
        if (busy || shown) { if (shown) cancel(); return }
        if (mode === "screen") { Quickshell.execDetached([ctl, "screen", Sh.screen.name]); return }
        busy = true
        grabP.command = [ctl, "grab", Sh.screen.name]; grabP.running = true
    }
    function cancel() { if (shown && info.file) Quickshell.execDetached(["rm", "-f", info.file]); shown = false }     // заморожений екран не лишаємо
    function take(x, y, w, h) {
        if (!shown) return
        const k = info.scale
        Quickshell.execDetached([ctl, "save", info.file, Math.round(x * k) + "", Math.round(y * k) + "", Math.round(w * k) + "", Math.round(h * k) + ""])
        shown = false
    }
    Process {
        id: grabP
        stdout: StdioCollector { onStreamFinished: {
            root.busy = false
            try { const j = JSON.parse(text); root.serial++; root.info = j; root.shown = true; Sh.close() } catch (e) { console.warn("[shot] " + e + " " + text) } } }
        onExited: root.busy = false
    }
    Connections { target: Sh; function onShot(mode) { root.start(mode) } }
    IpcHandler { target: "shot"
        function start(mode: string): void { root.start(mode) }
        function cancel(): void { root.cancel() }
        function take(x: int, y: int, w: int, h: int): void { root.take(x, y, w, h) }        // для перевірки
    }
    Timer { id: hold; interval: 220 }
    onShownChanged: if (!shown) hold.restart()

    LazyLoader {
        active: root.shown || hold.running
        PanelWindow {
            id: win
            screen: Sh.screen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "shot"
            WlrLayershell.keyboardFocus: root.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Item {
                id: st
                anchors.fill: parent
                focus: true
                property bool up: false
                readonly property bool on: up && root.shown && img.status === Image.Ready
                Component.onCompleted: up = true
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Escape) root.cancel()
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) root.take(0, 0, width, height)
                    e.accepted = true
                }
                Image { id: img; anchors.fill: parent; source: root.info.file ? "file://" + root.info.file + "?" + root.serial : ""; cache: false; visible: root.shown }

                // що вибрано зараз: область, яку тягнуть, або вікно під курсором
                property bool drag: false
                property real ax: 0; property real ay: 0
                readonly property var hoverWin: { for (const w of root.info.windows) if (ma.mouseX >= w.x && ma.mouseX < w.x + w.w && ma.mouseY >= w.y && ma.mouseY < w.y + w.h) return w; return null }
                readonly property real tx: drag ? Math.min(ax, ma.mouseX) : hoverWin ? hoverWin.x : 0
                readonly property real ty: drag ? Math.min(ay, ma.mouseY) : hoverWin ? hoverWin.y : 0
                readonly property real tw: drag ? Math.abs(ma.mouseX - ax) : hoverWin ? hoverWin.w : width
                readonly property real th: drag ? Math.abs(ma.mouseY - ay) : hoverWin ? hoverWin.h : height
                Item {
                    id: sel
                    x: st.tx; y: st.ty; width: st.tw; height: st.th
                    Behavior on x { enabled: !st.drag && st.on; NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                    Behavior on y { enabled: !st.drag && st.on; NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                    Behavior on width { enabled: !st.drag && st.on; NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                    Behavior on height { enabled: !st.drag && st.on; NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                }
                component Dim: Rectangle { color: "#000000"; opacity: st.on ? 0.46 : 0; Behavior on opacity { NumberAnimation { duration: 180 } } }
                Dim { width: parent.width; height: sel.y }
                Dim { y: sel.y + sel.height; width: parent.width; height: parent.height - y }
                Dim { y: sel.y; width: sel.x; height: sel.height }
                Dim { y: sel.y; x: sel.x + sel.width; width: parent.width - x; height: sel.height }
                Rectangle {
                    x: sel.x - 1; y: sel.y - 1; width: sel.width + 2; height: sel.height + 2; radius: st.drag ? 3 : 18
                    color: "transparent"; border.width: 2; border.color: S.accent; opacity: st.on ? 1 : 0
                    Behavior on radius { NumberAnimation { duration: 160 } }
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                }
                MouseArea {
                    id: ma
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.CrossCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    property bool down: false
                    onPressed: m => { if (m.button === Qt.RightButton) { root.cancel(); return } down = true; st.ax = m.x; st.ay = m.y }
                    onPositionChanged: m => { if (down && !st.drag && Math.hypot(m.x - st.ax, m.y - st.ay) > 5) st.drag = true }
                    onReleased: m => {
                        if (!down) return
                        down = false
                        const x = Math.max(0, st.tx), y = Math.max(0, st.ty), w = Math.min(st.width - x, st.tw), h = Math.min(st.height - y, st.th)
                        if (st.drag && (w < 4 || h < 4)) { st.drag = false; return }
                        root.take(x, y, w, h)
                    }
                }
                // розмір
                Item {
                    visible: st.on && (st.drag || st.hoverWin)
                    width: szT.implicitWidth + 26; height: 32
                    x: Math.max(8, Math.min(st.width - width - 8, sel.x + sel.width / 2 - width / 2))
                    y: sel.y + sel.height + 44 < st.height ? sel.y + sel.height + 10 : Math.max(8, sel.y + sel.height - 44)
                    Glass { r: 16; tint: S.a(S.bg, 0.86); rim: 0.6 }
                    T { id: szT; anchors.centerIn: parent; font.weight: Font.DemiBold; font.features: ({ "tnum": 1 }); text: Math.round(st.tw * root.info.scale) + " × " + Math.round(st.th * root.info.scale) }
                }
                // лупа — точно влучити в піксель
                Item {
                    visible: st.on && st.drag
                    width: 124; height: 124
                    x: ma.mouseX + 24 + width > st.width ? ma.mouseX - 24 - width : ma.mouseX + 24
                    y: ma.mouseY + 24 + height > st.height ? ma.mouseY - 24 - height : ma.mouseY + 24
                    Rectangle {
                        anchors.fill: parent; anchors.margins: 2; radius: 16; clip: true; color: S.bg
                        Image { source: img.source; cache: false; smooth: false; width: st.width * 6; height: st.height * 6; x: 60 - ma.mouseX * 6; y: 60 - ma.mouseY * 6 }
                        Rectangle { x: 60; width: 1; height: parent.height; color: S.a(S.accent, 0.7) }
                        Rectangle { y: 60; height: 1; width: parent.width; color: S.a(S.accent, 0.7) }
                    }
                    Glass { r: 18; rim: 1; lens: 9; glow: S.a(S.accent, 0.5) }
                }
                // підказка
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: st.on && !st.drag ? st.height - 84 : st.height + 10
                    Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.OutQuint } }
                    width: hintT.implicitWidth + 40; height: 44
                    Glass { r: 22; tint: S.a(S.bg, 0.86); rim: 0.7; lens: 8 }
                    T { id: hintT; anchors.centerIn: parent; text: "Тягни — область   ·   клік — вікно   ·   Enter — увесь екран   ·   Esc — скасувати" }
                }
            }
        }
    }
}
