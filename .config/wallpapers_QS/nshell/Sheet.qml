import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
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
    Timer { id: hold; interval: 230 }

    LazyLoader {
        active: sheet.alive
        PanelWindow {
            id: win
            screen: Sh.screen
            color: "transparent"
            anchors { top: true; left: sheet.side === "left"; right: sheet.side === "right" }
            margins { top: sheet.topGap; left: sheet.posX; right: 10 }
            implicitWidth: sheet.w
            implicitHeight: Math.min(sheet.maxH, (screen ? screen.height : 1080) - sheet.topGap - 10)
            mask: Region { item: card }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "nshell"
            WlrLayershell.keyboardFocus: sheet.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Timer { id: armT; property bool done: false; interval: 220; running: true; onTriggered: done = true }
            HyprlandFocusGrab { windows: [win]; active: sheet.open && armT.done; onCleared: if (sheet.open) Sh.close() }

            Rectangle {
                id: card
                width: parent.width
                height: Math.min(parent.height, ld.implicitHeight + sheet.pad * 2)
                radius: S.r
                color: S.panel
                border.width: 1; border.color: S.line
                clip: true
                property bool up: false
                Component.onCompleted: up = true
                readonly property bool on: up && sheet.open
                opacity: on ? 1 : 0
                transform: Translate { y: card.on ? 0 : -14; Behavior on y { NumberAnimation { duration: S.mid; easing.type: Easing.OutQuint } } }
                scale: on ? 1 : 0.97
                transformOrigin: sheet.side === "left" ? Item.TopLeft : sheet.side === "right" ? Item.TopRight : Item.Top
                Behavior on scale { NumberAnimation { duration: S.mid; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: S.fast + 40; easing.type: Easing.OutCubic } }
                layer.enabled: opacity < 1 || scale < 1; layer.smooth: true
                Behavior on height { NumberAnimation { duration: S.mid; easing.type: Easing.OutQuint } }
                Loader {
                    id: ld
                    x: sheet.pad; y: sheet.pad
                    width: parent.width - sheet.pad * 2
                    focus: true
                    sourceComponent: sheet.body
                }
                Keys.onEscapePressed: Sh.close()
            }
        }
    }
}
