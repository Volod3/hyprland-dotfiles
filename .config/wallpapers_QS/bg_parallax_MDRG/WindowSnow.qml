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
    // ListModel оновлюється на місці (за адресою вікна): раніше весь список шапок будувався заново
    // при кожному відкритті вікна — шапки на мить зникали й малювались наново («підмигування»)
    ListModel { id: capModel }

    function sync(list) {
        const want = {}
        for (const w of list) want[w.a] = w
        for (let i = capModel.count - 1; i >= 0; i--) {
            const it = capModel.get(i)
            const w = want[it.addr]
            if (!w) { capModel.remove(i); continue }
            if (it.wx !== w.x) capModel.setProperty(i, "wx", w.x)
            if (it.wy !== w.y) capModel.setProperty(i, "wy", w.y)
            if (it.ww !== w.w) capModel.setProperty(i, "ww", w.w)
            delete want[it.addr]
        }
        for (const a in want) {
            const w = want[a]
            let h = 0
            for (let k = 0; k < a.length; k++) h = (h * 31 + a.charCodeAt(k)) % 100003
            capModel.append({ addr: a, wx: w.x, wy: w.y, ww: w.w, seed: h % 997 + 5 })
        }
    }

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
                    ws.sync(cl.filter(c => c.mapped && !c.hidden && c.workspace.id === wsId && c.fullscreen < 2 && c.size[0] > 120)
                              .map(c => ({ x: c.at[0] - m.x, y: c.at[1] - m.y, w: c.size[0], a: c.address })))
                } catch (e) { }
            }
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (/^(openwindow|closewindow|movewindow|movewindowv2|workspace|workspacev2|changefloatingmode|fullscreen|resizewindow|activewindowv2|focusedmon|openlayer|closelayer|configreloaded)$/.test(ev.name))
                deb.restart()
        }
    }
    Timer { id: deb; interval: 120; onTriggered: ws.refresh() }
    // події Hyprland оновлюють шапки одразу; цей таймер — лише страховка (раніше кожні 2 с = два hyprctl)
    Timer { interval: 10000; repeat: true; running: ws.active; triggeredOnStart: true; onTriggered: ws.refresh() }

    Repeater {
        model: ws.active ? capModel : null
        SnowCap {
            required property real wx
            required property real wy
            required property real ww
            required seed                  // форма шапки — від адреси вікна, не «перестрибує»
            target: null
            active: true
            depth: 7
            radius: 18
            x: wx
            y: wy - depth * 1.15
            width: ww
        }
    }
}
