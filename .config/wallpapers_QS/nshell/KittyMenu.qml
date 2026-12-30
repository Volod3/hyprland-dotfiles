import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Контекстне меню kitty (правий клік) — рідне вікно Quickshell замість старого Qt-меню через Xwayland
//  (те то зникало, то не відкривалось, а кнопки не діяли, бо не знали сокета kitty).
//  Відкриває kitty.conf:  mouse_map right press ungrabbed launch --type=background sh -c '... ipc call kittymenu open SOCK WID SEL'
//  Дії виконує ~/.config/kitty/menuctl
// ═══════════════════════════════════════════════════════════════════
Scope {
    id: km

    property bool shown: false
    property string sock: ""
    property string wid: ""
    property bool hasSel: false
    property string shell: ""             // fish | bash | "" (працює інша програма)
    readonly property string ctl: S.home + "/.config/kitty/menuctl"
    property real px: 0
    property real py: 0
    property int sel: -1

    readonly property color cBg: S.panel
    readonly property color cHover: S.cardHi
    readonly property color cBorder: S.line
    readonly property color cAccent: S.accent
    readonly property color cText: S.text
    readonly property color cSub: S.a(S.sub, 0.85)
    readonly property string iconFont: S.icon

    readonly property var items: [
        { id: "copy", icon: "󰆏", text: Tr.t("Копіювати"), key: "Ctrl+C", needSel: true },
        { id: "paste", icon: "󰆒", text: Tr.t("Вставити"), key: "Ctrl+V" },
        { id: "sep" },
        { id: "output", icon: "󰆍", text: Tr.t("Копіювати вивід команди"), key: "" },
        { id: "screen", icon: "󰍹", text: Tr.t("Копіювати весь екран"), key: "" },
        { id: "sep" },
        { id: "shell", icon: "󰞷", text: km.shell === "bash" ? Tr.t("Повернутись у fish") : Tr.t("Увійти в bash"), key: "Ctrl+Alt+B", needShell: true },
        { id: "clear", icon: "󰃢", text: Tr.t("Очистити термінал"), key: "Ctrl+L" },
        { id: "sep" },
        { id: "font", icon: "󰛖", text: Tr.t("Скинути розмір шрифту"), key: "Ctrl+Shift+⌫" },
        { id: "reload", icon: "󰑓", text: Tr.t("Перечитати конфіг"), key: "Ctrl+Shift+F5" }
    ]

    function enabled(it) { return it.id !== "sep" && !(it.needSel && !km.hasSel) && !(it.needShell && km.shell === "") }

    function open(sock, wid, selection) {
        km.sock = sock; km.wid = wid; km.hasSel = false; km.shell = ""
        probeP.running = false; probeP.command = [km.ctl, "probe", sock, wid]; probeP.running = true     // чи є виділення і яка оболонка
        km.sel = -1
        posP.running = false; posP.running = true          // позиція курсора від Hyprland → тоді показати
    }
    function close() { km.shown = false }

    function run(it) {
        if (!it || !km.enabled(it)) return
        km.close()
        Quickshell.execDetached([km.ctl, it.id, km.sock, km.wid])
    }

    Process {
        id: probeP
        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); km.hasSel = j.sel; km.shell = j.shell } catch (e) {} } }
    }
    Process {
        id: posP
        command: ["hyprctl", "cursorpos"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split(",")
                km.px = (Number(p[0]) || 0) - (Sh.screen ? Sh.screen.x : 0)
                km.py = (Number(p[1]) || 0) - (Sh.screen ? Sh.screen.y : 0)
                km.shown = true
            }
        }
    }

    IpcHandler {
        target: "kittymenu"
        function open(sock: string, wid: string, selection: string): void { km.open(sock, wid, selection) }
        function close(): void { km.close() }
    }

    Binding { target: Sh; property: "kittyShown"; value: km.shown }
    onShownChanged: if (shown) { Sh.opened("kitty"); Sh.close() }
    Connections { target: Sh; function onOpened(who) { if (who !== "kitty") km.close() } }

    PanelWindow {
        id: mwin
        screen: Sh.screen
        visible: (km.shown || card.opacity > 0.01) && Sh.guarded
        color: "transparent"
        anchors { top: true; left: true; right: true; bottom: true }
        exclusionMode: ExclusionMode.Ignore
        mask: Region { x: card.x; y: card.y; width: km.shown ? card.width : 0; height: km.shown ? card.height : 0 }      // числа, а не item: item рахує місце лише раз — посеред анімації появи
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "nshell"
        WlrLayershell.keyboardFocus: km.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Rectangle {
            id: card
            width: 320
            height: col.implicitHeight + 12
            // біля курсора, але не за краєм екрана
            x: Math.max(8, Math.min(km.px + 2, mwin.width - width - 8))
            y: km.py + 2 + height > mwin.height - 8 ? Math.max(8, km.py - height - 2) : km.py + 2
            radius: S.rCard
            color: "transparent"
            Glass { tint: km.cBg; rim: 0.85; lens: 10; glow: S.a(S.accent, 0.3) }
            focus: km.shown

            opacity: km.shown ? 1 : 0
            scale: km.shown ? 1 : 0.94
            transformOrigin: Item.TopLeft
            Behavior on opacity { NumberAnimation { duration: km.shown ? 160 : 130 } }
            Behavior on scale { NumberAnimation { duration: 360; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
            Cascade { id: kcs }
            Connections { target: km; function onShownChanged() { if (km.shown) kcs.run(col, 16, 10) } }

            Keys.onEscapePressed: km.close()
            Keys.onUpPressed: { let i = km.sel; do { i = (i - 1 + km.items.length) % km.items.length } while (!km.enabled(km.items[i])); km.sel = i }
            Keys.onDownPressed: { let i = km.sel; do { i = (i + 1) % km.items.length } while (!km.enabled(km.items[i])); km.sel = i }
            Keys.onReturnPressed: km.run(km.items[km.sel])



            Column {
                id: col
                x: 6; y: 6
                width: parent.width - 12
                Repeater {
                    model: km.items
                    Item {
                        required property var modelData
                        required property int index
                        readonly property bool isSep: modelData.id === "sep"
                        readonly property bool ok: km.enabled(modelData)
                        width: col.width
                        height: isSep ? 9 : 34
                        Rectangle {
                            visible: parent.isSep
                            anchors.centerIn: parent
                            width: parent.width - 16; height: 1
                            color: km.cBorder
                        }
                        Rectangle {
                            visible: !parent.isSep
                            anchors.fill: parent
                            radius: 9
                            color: (km.sel === index || ma.containsMouse) && parent.ok ? km.cHover : "transparent"
                            Behavior on color { ColorAnimation { duration: 90 } }
                            Ic {
                                x: 10; anchors.verticalCenter: parent.verticalCenter
                                text: modelData.icon || ""
                                font.pixelSize: 15
                                color: parent.parent.ok ? km.cAccent : km.cSub
                            }
                            Text {
                                x: 36; anchors.verticalCenter: parent.verticalCenter
                                text: modelData.text || ""
                                font.pixelSize: S.px(13); font.family: S.sans
                                color: parent.parent.ok ? km.cText : km.cSub
                            }
                            Text { font.family: S.sans;
                                anchors.right: parent.right; anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.key || ""
                                font.pixelSize: S.px(11)
                                color: km.cSub
                            }
                            MouseArea {
                                id: ma
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: parent.parent.ok
                                cursorShape: Qt.PointingHandCursor
                                onEntered: km.sel = index
                                onClicked: km.run(modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
