import Quickshell
import Quickshell.Wayland
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Клік поза вікном — закрити його. Прозорий шар під усіма вікнами оболонки (але не під верхньою панеллю:
//  її кнопки працюють і тоді, коли щось відкрито). Існує, лише поки є що закривати.
//  Раніше це робив HyprlandFocusGrab: після повторного відкриття він інколи вважав клік усередині вікна кліком назовні —
//  панель ховалась під час прокрутки, а програма не встигала запуститись.
// ═══════════════════════════════════════════════════════════════════
PanelWindow {
    id: g
    readonly property bool want: Sh.busy
    property bool up: false
    onWantChanged: if (want) { gone.stop(); up = true } else gone.restart()
    Timer { id: gone; interval: 450; onTriggered: g.up = false }          // решта вікон ще зникає
    // у спокої — смужка в 1 піксель: вікна, що відкриваються, завжди лягають вище, і чекати на неї не треба (під повноекранною програмою зникає зовсім)
    visible: up || Sh.keep
    implicitHeight: 1
    onBackingWindowVisibleChanged: Sh.guarded = backingWindowVisible
    screen: Sh.screen
    anchors { top: true; bottom: g.up; left: true; right: true }
    margins.top: S.barH
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    mask: Region { width: g.want ? g.width : 0; height: g.want ? g.height : 0 }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "shell-guard"
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: Sh.dismiss() }
}
