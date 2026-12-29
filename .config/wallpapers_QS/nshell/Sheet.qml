import Quickshell
import Quickshell.Wayland
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Спливна картка оболонки. Вміст створюється лише коли відкрита і звільняється після закриття.
//    Sheet { name: "dash"; side: "left"; w: 400; body: Component { … } }
// ═══════════════════════════════════════════════════════════════════
Scope {
    id: sheet
    property string name: ""
    property string side: "left"           // left | center | right
    property int w: 400
    property int maxH: 2000
    property int pad: 16
    property real posX: 10                 // для side: "left"
    property int topGap: S.top
    property Component body
    property bool open: Sh.active === name
    readonly property bool alive: open || hold.running
    onOpenChanged: if (!open) hold.restart()
    Timer { id: hold; interval: 260 }

    LazyLoader {
        active: sheet.alive && Sh.guarded
        PanelWindow {
            id: win
            screen: Sh.screen
            color: "transparent"
            anchors { top: true; left: sheet.side === "left"; right: sheet.side === "right" }
            margins { top: sheet.topGap; left: sheet.posX; right: 10 }
            implicitWidth: sheet.w
            implicitHeight: Math.min(sheet.maxH, (screen ? screen.height : 1080) - sheet.topGap - 10)
            mask: Region { width: sheet.open ? win.width : 0; height: sheet.open ? card.height : 0 }      // числа, а не item: item рахує місце лише раз — посеред анімації появи
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "glass"
            WlrLayershell.keyboardFocus: sheet.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Timer { id: armT; property bool done: false; interval: 220; running: true; onTriggered: done = true }

            Rectangle {
                id: card
                width: parent.width
                height: Math.min(parent.height, ld.implicitHeight + sheet.pad * 2)
                radius: S.r
                color: "transparent"
                Backdrop { id: bd; settle: Sh.settle; screen: win.screen; active: true; onReadyChanged: if (ready) { card.up = true; cs.run(ld.item) } }
                Liquid {
                    backdrop: bd; tint: S.liquid; r: S.r; glow: S.a(S.accent, 0.3); shine: card.on
                    at: Qt.point(sheet.side === "left" ? sheet.posX : sheet.side === "right" ? bd.size.width - 10 - win.width : (bd.size.width - win.width) / 2, sheet.topGap)
                }
                Cascade { id: cs }
                property bool up: false
                readonly property bool on: up && sheet.open
                opacity: on ? 1 : sheet.open && bd.warm ? 0.01 : 0
                transform: Translate { y: card.on ? 0 : -18; Behavior on y { NumberAnimation { duration: S.mid; easing.type: Easing.OutQuint } } }
                scale: on ? 1 : sheet.open ? 0.84 : 0.93
                transformOrigin: sheet.side === "left" ? Item.TopLeft : sheet.side === "right" ? Item.TopRight : Item.Top
                Behavior on scale { NumberAnimation { duration: sheet.open ? 480 : 200; easing.type: sheet.open ? Easing.OutBack : Easing.InQuad; easing.overshoot: 1.05 } }
                Behavior on opacity { NumberAnimation { duration: S.fast + 40; easing.type: Easing.OutCubic } }
                layer.enabled: opacity < 1 || scale < 1; layer.smooth: true
                Behavior on height { enabled: armT.done; NumberAnimation { duration: S.mid; easing.type: Easing.OutQuint } }
                Item {                      // вміст обрізається по картці: під час зміни висоти нічого не стирчить
                    anchors.fill: parent; anchors.margins: 1; clip: true
                    Loader {
                        id: ld
                        x: sheet.pad - 1; y: sheet.pad - 1
                        width: parent.width + 2 - sheet.pad * 2
                        focus: true
                        sourceComponent: sheet.body
                    }
                }
                Keys.onEscapePressed: Sh.close()
            }
        }
    }
}
