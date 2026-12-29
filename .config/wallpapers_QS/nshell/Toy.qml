import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

// Предмет теми на робочому столі: стоїть під вікнами, у куті основного екрана; тягни за смужку вгорі — запам'ятає місце.
// live — чи варто рухатись: стіл видно й не «Економія». На меншому чи більшому екрані сам змінює розмір.
PanelWindow {
    id: t
    property string key: "toy"
    property real w: 300
    property real h: 290
    property real defDx: 0                 // зсув типового місця (щоб дві речі не стали одна на одну)
    property real defDy: 0
    default property alias items: box.data
    property Item hit: box
    screen: Sh.screens[0]
    readonly property var mon: Hyprland.monitors.values.find(m => screen && m.name === screen.name) || null
    readonly property bool covered: !!mon && !!mon.activeWorkspace && mon.activeWorkspace.toplevels.values.length > 0
    readonly property bool live: !covered && Stat.profile !== "power-saver"
    readonly property bool hover: hh.hovered
    readonly property real sw: screen ? screen.width : 1920
    readonly property real sh: screen ? screen.height : 1080
    readonly property real k: Math.max(0.62, Math.min(1.5, Math.min(sw / 1920, sh / 1080)))
    color: "transparent"; exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Bottom; WlrLayershell.namespace: "nshell-toy"
    anchors { left: true; top: true }
    implicitWidth: Math.round(w * k); implicitHeight: Math.round((h + 22) * k)
    mask: Region { item: area }
    Item { id: area; anchors.fill: parent }
    HoverHandler { id: hh; parent: t.contentItem }
    Item {
        width: t.w; height: t.h + 22; scale: t.k; transformOrigin: Item.TopLeft
        Item {
            id: box; y: 22; width: t.w; height: t.h
            property real pop: 0
            opacity: pop; scale: 0.9 + 0.1 * pop
            Behavior on pop { NumberAnimation { duration: 700; easing.type: Easing.OutBack } }
            Component.onCompleted: pop = 1
        }
        DragHandle { id: dh; win: t; key: t.key; defX: t.sw - t.implicitWidth - Math.round((56 - t.defDx) * t.k); defY: t.sh - t.implicitHeight - Math.round((96 - t.defDy) * t.k); color: S.text; accent: S.accent
                     opacity: t.hover ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 240 } } }
    }
}
