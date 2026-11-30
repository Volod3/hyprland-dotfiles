import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Сніг на вікнах (зимовий режим): снігові шапки на верхніх краях вікон поточного робочого столу.
//  Малюється в шарі позаду вікон — тож видно рівно ту частину, що «лежить» над вікном (у проміжку).
//  Оновлюється від подій Hyprland (відкрив / закрив / посунув / інший стіл) + раз на 2 с про всяк випадок.
// ═══════════════════════════════════════════════════════════════════
Item {
    id: ws
    property bool active: false
    property var screenObj: null
    property var wins: []

    function refresh() { if (ws.active && !q.running) q.running = true }

    Process {
        id: q
        command: ["sh", "-c", "hyprctl -j monitors; printf '\\036'; hyprctl -j clients"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parts = text.split("\u001e")
                    const mons = JSON.parse(parts[0]), cl = JSON.parse(parts[1])
                    const name = ws.screenObj ? ws.screenObj.name : ""
                    const m = mons.find(x => x.name === name) || mons[0]
                    const wsId = m.activeWorkspace.id
                    ws.wins = cl.filter(c => c.mapped && !c.hidden && c.workspace.id === wsId && !c.fullscreen && c.size[0] > 120)
                                .map(c => ({ x: c.at[0] - m.x, y: c.at[1] - m.y, w: c.size[0], a: c.address }))
                } catch (e) { ws.wins = [] }
            }
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (/^(openwindow|closewindow|movewindow|movewindowv2|workspace|workspacev2|changefloatingmode|fullscreen|resizewindow|activewindowv2|focusedmon)$/.test(ev.name))
                deb.restart()
        }
    }
    Timer { id: deb; interval: 120; onTriggered: ws.refresh() }
    // події Hyprland оновлюють шапки одразу; цей таймер — лише страховка (раніше кожні 2 с = два hyprctl)
    Timer { interval: 10000; repeat: true; running: ws.active; triggeredOnStart: true; onTriggered: ws.refresh() }

    Repeater {
        model: ws.active ? ws.wins : []
        SnowCap {
            required property var modelData
            required property int index
            target: null
            active: true
            depth: 11
            radius: 14
            seed: index * 7 + 5
            x: modelData.x
            y: modelData.y - depth * 1.45
            width: modelData.w
        }
    }
}
