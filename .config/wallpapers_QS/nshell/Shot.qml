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
                readonly property var hoverWin: { if (acts.over === "full" || acts.over === "esc") return null; for (const w of root.info.windows) if (ma.mouseX >= w.x && ma.mouseX < w.x + w.w && ma.mouseY >= w.y && ma.mouseY < w.y + w.h) return w; return null }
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
                        if (!st.drag && acts.hit(m.x, m.y)) {              // клік по картці
                            if (acts.over === "esc") root.cancel(); else if (acts.over === "full") root.take(0, 0, st.width, st.height)
                            return
                        }
                        root.take(x, y, w, h)
                    }
                }
                // розмір
                Item {
                    visible: st.on && (st.drag || st.hoverWin && acts.over === "" && y + height < acts.y)
                    width: szT.implicitWidth + 32; height: 38
                    x: Math.max(8, Math.min(st.width - width - 8, sel.x + sel.width / 2 - width / 2))
                    y: sel.y + sel.height + 50 < st.height ? sel.y + sel.height + 10 : Math.max(8, sel.y + sel.height - 50)
                    Glass { r: 19; tint: S.a(S.bg, 0.86); rim: 0.6 }
                    T { id: szT; anchors.centerIn: parent; font.pixelSize: S.px(16); font.weight: Font.DemiBold; font.features: ({ "tnum": 1 }); text: Math.round(st.tw * root.info.scale) + " × " + Math.round(st.th * root.info.scale) }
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
                // що можна зробити: чотири великі картки. Та, що спрацює від кліку просто зараз, підсвічена
                Item {
                    id: acts
                    readonly property bool on: st.on && !st.drag
                    readonly property string now: over !== "" ? over : st.hoverWin ? "win" : "full"
                    readonly property string over: { if (!on) return ""
                        const p = acts.mapFromItem(ma, ma.mouseX, ma.mouseY)
                        for (let i = 0; i < reps.count; i++) { const c = reps.itemAt(i); if (c && p.x >= rowA.x + c.x && p.x < rowA.x + c.x + c.width && p.y >= rowA.y && p.y < rowA.y + c.height) return c.modelData.id }
                        return "" }
                    function hit(x, y) { const p = acts.mapFromItem(ma, x, y); return p.x >= 0 && p.y >= 0 && p.x < width && p.y < height }
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: rowA.width + 32; height: rowA.height + 32 + 38
                    property real k: on ? 1 : 0                        // не через y: інакше на старті панель летіла б згори
                    Behavior on k { NumberAnimation { duration: 520; easing.type: Easing.OutQuint } }
                    y: st.height - height - 40 + (height + 60) * (1 - k)
                    opacity: on ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 260 } }
                    Glass { r: 34; tint: S.a(S.bg, 0.88); rim: 0.9; lens: 12; glow: S.a(S.accent, 0.18) }
                    Row {
                        id: rowA
                        x: 16; y: 16; spacing: 10
                        Repeater {
                            id: reps
                            model: [ { id: "area", t: Tr.t("Область"), k: Tr.t("тягни мишкою") }, { id: "win", t: Tr.t("Вікно"), k: Tr.t("клік по вікну") },
                                     { id: "full", t: Tr.t("Увесь екран"), k: "Enter" }, { id: "esc", t: Tr.t("Скасувати"), k: "Esc" } ]
                            Item {
                                id: card
                                required property var modelData
                                required property int index
                                readonly property bool hot: acts.now === modelData.id
                                readonly property color ink: hot ? S.onAccent : S.text
                                width: 186; height: 142
                                property real k: 0
                                transform: Translate { y: 34 * (1 - card.k) }
                                opacity: k
                                SequentialAnimation { running: st.on; PauseAnimation { duration: 60 + card.index * 55 } NumberAnimation { target: card; property: "k"; to: 1; duration: 480; easing.type: Easing.OutQuint } }
                                Rectangle {
                                    anchors.fill: parent; radius: 22; color: card.hot ? S.accent : S.a(S.text, 0.07)
                                    scale: 1
                                    Behavior on color { ColorAnimation { duration: 220 } }
                                    Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutBack } }
                                }
                                // малюнок дії
                                Item {
                                    anchors.horizontalCenter: parent.horizontalCenter; y: 18; width: 54; height: 38
                                    Repeater {                           // область — рамка з куточків, що дихає
                                        model: card.modelData.id === "area" ? 4 : 0
                                        Item {
                                            id: cor
                                            required property int index
                                            property real p: 0
                                            width: 14; height: 14; x: index % 2 ? 40 - p : p; y: index > 1 ? 24 - p : p
                                            rotation: [0, 90, 270, 180][index]
                                            SequentialAnimation on p { running: acts.on; loops: Animation.Infinite; NumberAnimation { to: 4; duration: 700; easing.type: Easing.InOutSine } NumberAnimation { to: 0; duration: 700; easing.type: Easing.InOutSine } }
                                            Rectangle { width: 14; height: 3; radius: 1.5; color: card.ink } Rectangle { width: 3; height: 14; radius: 1.5; color: card.ink }
                                        }
                                    }
                                    Rectangle { visible: card.modelData.id === "win"; anchors.centerIn: parent; width: 50; height: 36; radius: 9; color: "transparent"; border.width: 3; border.color: card.ink
                                        Rectangle { x: 3; y: 9; width: parent.width - 6; height: 3; color: card.ink } }
                                    Item { visible: card.modelData.id === "full"; anchors.fill: parent
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 52; height: 30; radius: 6; color: "transparent"; border.width: 3; border.color: card.ink
                                            Rectangle { anchors.fill: parent; anchors.margins: 6; radius: 2; color: card.ink } }
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 35; width: 22; height: 3; radius: 1.5; color: card.ink } }
                                    Item { visible: card.modelData.id === "esc"; anchors.centerIn: parent; width: 30; height: 30; rotation: 45
                                        Rectangle { anchors.centerIn: parent; width: 34; height: 3.4; radius: 2; color: card.ink } Rectangle { anchors.centerIn: parent; width: 3.4; height: 34; radius: 2; color: card.ink } }
                                }
                                T { anchors.horizontalCenter: parent.horizontalCenter; y: 66; text: card.modelData.t; font.pixelSize: S.px(18); font.weight: Font.DemiBold; color: card.ink }
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter; y: 99; width: kt.implicitWidth + 24; height: 28; radius: 9
                                    color: card.hot ? S.a(S.onAccent, 0.14) : S.a(S.text, 0.10); border.width: 1; border.color: S.a(card.ink, 0.22)
                                    T { id: kt; anchors.centerIn: parent; text: card.modelData.k; color: card.ink; font.pixelSize: S.px(14) }
                                }
                            }
                        }
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 15; spacing: 9
                        Text { text: "󰅌"; font.family: S.icon; font.pixelSize: 16; color: S.accent; anchors.verticalCenter: parent.verticalCenter }
                        T { text: Tr.t("Знімок одразу в буфері: вставити — Ctrl+V, історія — Win+V"); font.pixelSize: S.px(14); color: S.a(S.text, 0.85); anchors.verticalCenter: parent.verticalCenter }
                    }
                }
            }
        }
    }
}
