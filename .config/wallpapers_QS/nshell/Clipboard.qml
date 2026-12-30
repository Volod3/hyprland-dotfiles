import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Буфер обміну (як Klipper у KDE): Win+V або значок у waybar.
//  Відкрити/закрити:  qs -p ~/.config/wallpapers_QS/bg_clipboard/shell.qml ipc call clipboard toggle
//  Історію збирає ~/.config/wallpapers_QS/tools/clipd watch (автозапуск).
//  Клавіші: ↑/↓ — вибір, Enter — скопіювати, Delete — видалити, Ctrl+P — закріпити,
//           Tab — фільтр, Esc — закрити, просто друкуй — пошук.
// ═══════════════════════════════════════════════════════════════════
Scope {
    id: root

    readonly property string ctl: Quickshell.env("HOME") + "/.config/wallpapers_QS/tools/clipd"
    property bool shown: false
    property var items: []
    property string query: ""
    property int filter: 0            // 0 усе, 1 текст, 2 зображення, 3 закріплені
    property int sel: 0
    property bool confirmClear: false
    property real openedAt: 0
    property string lastJson: ""
    Component.onCompleted: refresh()          // історія готова ще до першого відкриття

    readonly property color cBg: S.panel
    readonly property color cCard: S.card
    readonly property color cCardHover: S.cardHi
    readonly property color cBorder: S.line
    readonly property color cAccent: S.accent
    readonly property color cPink: S.accent2
    readonly property color cOnAccent: S.onAccent
    readonly property color cText: S.text
    readonly property color cSub: S.sub
    readonly property color cWarn: S.warn
    readonly property string iconFont: S.icon

    readonly property var shownItems: {
        const q = root.query.toLowerCase()
        const list = root.items.filter(it => {
            if (root.filter === 1 && it.kind !== "text") return false
            if (root.filter === 2 && it.kind !== "image" && !it.thumb) return false
            if (root.filter === 3 && !it.pinned) return false
            if (q.length && (it.kind !== "text" || it.preview.toLowerCase().indexOf(q) < 0)) return false
            return true
        })
        // закріплені — нагору, решта — від нових до старих (sort у QML не зберігає порядок рівних)
        return list.filter(it => it.pinned).concat(list.filter(it => !it.pinned))
    }
    onShownItemsChanged: if (root.sel >= root.shownItems.length) root.sel = Math.max(0, root.shownItems.length - 1)

    function openNow() {
        root.query = ""; root.filter = 0; root.sel = 0; root.confirmClear = false
        root.openedAt = Date.now()
        root.refresh()
        root.shown = true
    }
    function close() { root.shown = false }
    function refresh() { lister.running = false; lister.running = true }
    function run(args) { runner.command = [root.ctl].concat(args); runner.running = true }
    function pick(it) {
        if (!it) return
        Quickshell.execDetached([root.ctl, "copy", it.id])
        root.close()
    }
    function remove(it) { if (it) root.run(["delete", it.id]) }
    function pin(it) { if (it) root.run(["pin", it.id]) }
    function clearAll() {
        if (!root.confirmClear) { root.confirmClear = true; clearReset.restart(); return }
        root.confirmClear = false
        root.run(["clear"])
    }
    function ago(t) {
        const s = Math.max(0, Math.floor(Date.now() / 1000 - t))
        if (s < 60) return Tr.t("щойно")
        if (s < 3600) return Math.floor(s / 60) + Tr.t(" хв тому")
        if (s < 86400) return Math.floor(s / 3600) + Tr.t(" год тому")
        const d = Math.floor(s / 86400)
        return d === 1 ? Tr.t("вчора") : d + Tr.t(" дн тому")
    }
    function sizeText(n) { return n > 1048576 ? (n / 1048576).toFixed(1) + Tr.t(" МБ") : Math.max(1, Math.round(n / 1024)) + Tr.t(" КБ") }

    Timer { id: clearReset; interval: 3000; onTriggered: root.confirmClear = false }

    KittyMenu {}            // контекстне меню kitty (правий клік) — KittyMenu.qml

    Connections { target: Sh; function onClipboard() { if (root.shown) root.close(); else if (Date.now() - root.closedAt > 300) root.openNow() } }
    property double closedAt: 0
    onShownChanged: if (!shown) { closedAt = Date.now(); Sh.hiddenAt = Date.now() } else { Sh.opened("clip"); Sh.close() }
    Connections { target: Sh; function onOpened(who) { if (who !== "clip") root.close() } }
    IpcHandler {
        target: "clipboard"
        function toggle(): void { if (root.shown) root.close(); else root.openNow() }
        function close(): void { root.close() }
    }

    Process {
        id: lister
        command: [root.ctl, "list"]
        stdout: StdioCollector {
            // список перебудовується лише коли історія справді змінилась (інакше всі картинки щоразу
            // перезавантажувались і якийсь час були порожніми)
            onStreamFinished: {
                if (text === root.lastJson) return
                root.lastJson = text
                try { root.items = JSON.parse(text) } catch (e) { root.items = [] }
            }
        }
    }
    Process {
        id: runner
        onExited: root.refresh()
    }

    Binding { target: Sh; property: "clipShown"; value: root.shown }

    component Icon: Ic { color: root.cText }
    component Label: Text { font.family: S.sans;
        color: root.cText
        font.pixelSize: S.px(13)
        verticalAlignment: Text.AlignVCenter
    }
    component IconBtn: Rectangle {
        id: ib
        property string icon: ""
        property color tint: root.cSub
        property bool on: false
        signal clicked()
        width: 28; height: 28; radius: 9
        color: ma.containsMouse ? root.cCardHover : (on ? S.a(S.accent, 0.16) : "transparent")
        Behavior on color { ColorAnimation { duration: 120 } }
        Icon { anchors.centerIn: parent; text: ib.icon; font.pixelSize: 14; color: ma.containsMouse ? root.cText : ib.tint }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ib.clicked() }
    }

    PanelWindow {
        id: win
        screen: Sh.screen
        visible: (root.shown || card.opacity > 0.01) && Sh.guarded
        color: "transparent"
        anchors { top: true; left: true }          // позицію задає ручка (DragHandle); типово — праворуч під значком буфера
        margins { top: S.top; left: (screen ? screen.width : 1920) - 480 - 10 }
        implicitWidth: 480
        implicitHeight: 620
        mask: Region { width: root.shown ? win.width : 0; height: root.shown ? win.height : 0 }      // числа, а не item: item рахує місце лише раз — посеред анімації появи
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "glass"
        WlrLayershell.keyboardFocus: root.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Rectangle {
            id: card
            width: parent.width
            height: parent.height
            radius: S.r
            color: "transparent"
            Backdrop { id: bd; settle: Sh.settle; screen: win.screen; active: win.visible; onReadyChanged: card.up = ready }
            Liquid { backdrop: bd; tint: S.liquid; glow: S.a(S.accent, 0.3); shine: card.on; at: Qt.point(win.margins.left, win.margins.top) }
            property bool up: false
            readonly property bool on: up && root.shown

            opacity: on ? 1 : root.shown && bd.warm ? 0.01 : 0
            scale: on ? 1 : root.shown ? 0.84 : 0.93
            x: on ? 0 : 18
            transformOrigin: Item.TopRight
            Behavior on opacity { NumberAnimation { duration: 200 } }
            Behavior on scale { NumberAnimation { duration: root.shown ? 480 : 200; easing.type: root.shown ? Easing.OutBack : Easing.InQuad; easing.overshoot: 1.05 } }
            Behavior on x { NumberAnimation { duration: S.mid; easing.type: Easing.OutQuint } }
            layer.enabled: true
            layer.smooth: true

            // ручка: перетягнути вікно куди зручно (подвійний клік — на місце)
            DragHandle { win: win; key: "clipboard"; defX: (win.screen ? win.screen.width : 1920) - 480 - 10; defY: S.top
                         color: root.cText; accent: S.accent }



            Column {
                id: body
                x: 16; y: 16
                width: parent.width - 32
                spacing: 12

                // ── заголовок ──
                Item {
                    width: parent.width; height: 30
                    Row {
                        spacing: 10
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle {
                            width: 30; height: 30; radius: 10
                            color: S.card
                            Icon { anchors.centerIn: parent; text: "󰅌"; font.pixelSize: 16 }
                        }
                        Dot { anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Буфер обміну"); font.pixelSize: S.hpx(26) }
                        Label { anchors.verticalCenter: parent.verticalCenter; text: root.items.length ? root.items.length + "" : ""; color: root.cSub; font.pixelSize: S.px(12) }
                    }
                    Rectangle {
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        height: 32; radius: 16
                        width: clrW.advanceWidth + 26 + Math.round(clr.font.pixelSize * 1.62)
                        TextMetrics { id: clrW; font: clr.font; text: Tr.t("Точно очистити?") }
                        visible: root.items.length > 0
                        color: cma.containsMouse || root.confirmClear ? S.a(S.warn, 0.18) : root.cCard
                        Behavior on color { ColorAnimation { duration: 160 } }
                        Glass { rim: 0.4; lens: 5 }
                        IconText {
                            id: clr; anchors.centerIn: parent
                            icon: "󰆴"; text: root.confirmClear ? Tr.t("Точно очистити?") : Tr.t("Очистити")
                            font.family: S.sans; font.pixelSize: S.px(12)
                            color: root.confirmClear || cma.containsMouse ? root.cWarn : root.cSub
                        }
                        MouseArea { id: cma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clearAll() }
                    }
                }

                // ── пошук ──
                Rectangle {
                    width: parent.width; height: 42; radius: 21
                    color: root.cCard
                    Glass { rim: search.activeFocus ? 0.7 : 0.4; lens: 6 }
                    Icon { x: 13; anchors.verticalCenter: parent.verticalCenter; text: "󰍉"; color: root.cSub; font.pixelSize: 15 }
                    TextInput { font.family: S.sans;
                        id: search
                        anchors.fill: parent; anchors.leftMargin: 38; anchors.rightMargin: 12
                        verticalAlignment: TextInput.AlignVCenter
                        color: root.cText; font.pixelSize: S.px(14)
                        selectionColor: root.cAccent; selectedTextColor: root.cOnAccent
                        clip: true
                        text: root.query
                        onTextChanged: { root.query = text; root.sel = 0 }
                        Connections {
                            target: root
                            function onShownChanged() { if (root.shown) { search.text = ""; search.forceActiveFocus() } }
                        }
                        Keys.onPressed: (e) => {
                            const n = root.shownItems.length
                            if (e.key === Qt.Key_Escape) { root.close(); e.accepted = true }
                            else if (e.key === Qt.Key_Down) { root.sel = Math.min(n - 1, root.sel + 1); e.accepted = true }
                            else if (e.key === Qt.Key_Up) { root.sel = Math.max(0, root.sel - 1); e.accepted = true }
                            else if (e.key === Qt.Key_PageDown) { root.sel = Math.min(n - 1, root.sel + 5); e.accepted = true }
                            else if (e.key === Qt.Key_PageUp) { root.sel = Math.max(0, root.sel - 5); e.accepted = true }
                            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.pick(root.shownItems[root.sel]); e.accepted = true }
                            else if (e.key === Qt.Key_Delete && (!search.text.length || search.cursorPosition === search.text.length)) {
                                root.remove(root.shownItems[root.sel]); e.accepted = true
                            }
                            else if (e.key === Qt.Key_P && (e.modifiers & Qt.ControlModifier)) { root.pin(root.shownItems[root.sel]); e.accepted = true }
                            else if (e.key === Qt.Key_Tab) { root.filter = (root.filter + 1) % 4; root.sel = 0; e.accepted = true }
                            else if (e.key === Qt.Key_Backtab) { root.filter = (root.filter + 3) % 4; root.sel = 0; e.accepted = true }
                        }
                        Text { font.family: S.sans;
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !search.text.length
                            text: Tr.t("Шукати в історії…")
                            color: S.a(S.sub, 0.75); font.pixelSize: S.px(14)
                        }
                    }
                }

                // ── фільтри ──
                Row {
                    spacing: 6
                    Repeater {
                        model: [
                            { name: Tr.t("Усе"), icon: "󰒺" },
                            { name: Tr.t("Текст"), icon: "󰦨" },
                            { name: Tr.t("Зображення"), icon: "󰋩" },
                            { name: Tr.t("Закріплені"), icon: "󰐃" }
                        ]
                        Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool on: root.filter === index
                            height: 28; radius: 14
                            width: chip.implicitWidth + 24
                            color: on ? root.cAccent : (fma.containsMouse ? root.cCardHover : root.cCard)
                            Glass { rim: on ? 0.8 : 0.36; lens: 4 }
                            Behavior on color { ColorAnimation { duration: 140 } }
                            IconText {
                                id: chip; anchors.centerIn: parent
                                icon: modelData.icon; text: modelData.name
                                font.family: S.sans; font.pixelSize: S.px(12)
                                color: parent.on ? root.cOnAccent : root.cText
                            }
                            MouseArea { id: fma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.filter = index; root.sel = 0 } }
                        }
                    }
                }

                // ── список ──
                Item {        // список + смуга прокрутки разом (у Column прив'язки anchors не працюють)
                    width: parent.width
                    height: card.height - y - 16 - 26
                    ListView {
                        id: list
                        width: parent.width - 14         // місце для смуги прокрутки
                        height: parent.height
                        clip: true
                        spacing: 6
                        model: root.shownItems
                        currentIndex: root.sel
                        highlightFollowsCurrentItem: false
                        boundsBehavior: Flickable.StopAtBounds
                        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                        add: Transition { NumberAnimation { properties: "opacity"; from: 0; to: 1; duration: 160 } }
                        displaced: Transition { NumberAnimation { property: "opacity"; to: 1; duration: 160 } NumberAnimation { properties: "y"; duration: 180; easing.type: Easing.OutQuint } }

                        delegate: Rectangle {
                            id: row
                            required property var modelData
                            required property int index
                            readonly property bool isSel: index === root.sel
                            readonly property bool isImg: modelData.kind === "image" || !!modelData.thumb
                            width: ListView.view.width
                            height: isImg ? 112 : Math.min(84, txt.implicitHeight + 38)
                            radius: 14
                            color: isSel ? S.a(S.accent, 0.14) : (rma.containsMouse ? root.cCardHover : root.cCard)
                            Behavior on color { ColorAnimation { duration: 110 } }
                            Glass { rim: row.isSel ? 0.6 : 0.32; lens: 6; glow: row.isSel ? S.a(S.accent, 0.6) : "transparent" }

                            MouseArea {
                                id: rma
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                onEntered: root.sel = row.index
                                onClicked: (m) => { if (m.button === Qt.MiddleButton) root.remove(row.modelData); else root.pick(row.modelData) }
                            }

                            // вміст
                            Text {
                                id: txt
                                visible: !row.isImg
                                x: 14; y: 10
                                width: parent.width - 28 - (rma.containsMouse || row.isSel ? 66 : 0)
                                text: row.isImg ? "" : row.modelData.preview.replace(/\t/g, "    ").replace(/\n{3,}/g, "\n\n")
                                color: root.cText; font.pixelSize: S.px(13); font.family: S.sans
                                wrapMode: Text.Wrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }
                            Rectangle {
                                visible: row.isImg
                                x: 10; y: 10
                                width: Math.min(parent.width * 0.55, Math.max(60, pic.implicitWidth > 0 ? 70 * pic.implicitWidth / pic.implicitHeight : 120))
                                height: 70; radius: 10
                                color: Qt.rgba(0, 0, 0, 0.25)
                                RoundImage {              // кути справді заокруглені (clip обрізав лише прямокутником)
                                    id: pic
                                    anchors.fill: parent
                                    source: row.isImg ? "file://" + (row.modelData.thumb || row.modelData.path) : ""
                                    radius: 10
                                    maxSide: 280
                                }
                            }
                            // підпис унизу
                            IconText {
                                x: 14
                                anchors.bottom: parent.bottom; anchors.bottomMargin: 8
                                icon: row.modelData.pinned ? "󰐃" : ""
                                font.pixelSize: S.px(11); color: root.cSub
                                font.family: S.sans
                                text: root.ago(row.modelData.time) + " · " +
                                      (row.modelData.thumb ? Tr.t("файл · ") + row.modelData.thumb.split("/").pop()
                                       : row.isImg ? Tr.t("зображення · ") + root.sizeText(row.modelData.size)
                                                 : row.modelData.chars + Tr.t(" симв.") + (row.modelData.lines > 1 ? " · " + row.modelData.lines + Tr.t(" рядк.") : ""))
                            }
                            // кнопки (видно при наведенні / виборі)
                            Row {
                                anchors.right: parent.right; anchors.rightMargin: 8
                                anchors.top: parent.top; anchors.topMargin: 8
                                spacing: 4
                                opacity: rma.containsMouse || row.isSel ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 120 } }
                                IconBtn { icon: "󰐃"; on: !!row.modelData.pinned; tint: row.modelData.pinned ? root.cPink : root.cSub; onClicked: root.pin(row.modelData) }
                                IconBtn { icon: "󰆴"; tint: root.cWarn; onClicked: root.remove(row.modelData) }
                            }
                        }

                        // порожньо
                        Column {
                            anchors.centerIn: parent
                            visible: list.count === 0
                            spacing: 8
                            Icon { anchors.horizontalCenter: parent.horizontalCenter; text: root.query.length ? "󰍉" : "󰅌"; font.pixelSize: 42; color: Qt.rgba(0.6, 0.64, 0.71, 0.5) }
                            Label {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.query.length ? Tr.t("Нічого не знайдено") : (root.filter === 3 ? Tr.t("Немає закріплених записів") : Tr.t("Історія порожня — скопіюй щось"))
                                color: root.cSub
                            }
                        }
                    }
                    ScrollPad { flick: list; color: root.cText; accent: root.cAccent }
                }
            }

            // підказка
            Label {
                anchors.bottom: parent.bottom; anchors.bottomMargin: 10
                anchors.horizontalCenter: parent.horizontalCenter
                text: Tr.t("Enter — вставити в буфер · Del — видалити · Ctrl+P — закріпити · Tab — фільтр")
                color: S.a(S.sub, 0.75); font.pixelSize: S.px(11)
            }
        }
    }
}
