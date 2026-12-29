import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Чи видно шпалери: для кожного екрана — «на весь екран» (F11 / Win+F) і «закриті вікнами».
//  Тоді паралакс, хвилька, самоплив, сніг і опитування курсора стають на паузу: на вигляд нічого
//  не змінюється (їх і так не видно), але відеочіп і процесор не малюють кадри даремно.
//  «На весь екран» — пауза завжди; «закриті вікнами» — якщо ввімкнено Win+I → Живлення → «Пауза шпалер під вікнами».
// ═══════════════════════════════════════════════════════════════════
Item {
    id: cov
    property bool pauseCovered: true          // perf.wall_pause
    property real threshold: 0.72             // частка екрана під вікнами, з якої шпалери вважаються закритими
    property var hidden: ({})                 // ім'я екрана → true, якщо шпалери не видно
    readonly property bool allHidden: {
        const s = Quickshell.screens
        if (s.length === 0) return false
        for (let i = 0; i < s.length; i++) if (hidden[s[i].name] !== true) return false
        return true
    }
    function isHidden(name) { return hidden[name] === true }
    // лише «на весь екран» (F11 / Win+F): шпалер не видно зовсім — тоді й сніг можна зупинити
    // (під звичайними вікнами сніг видно в проміжках — він має падати)
    property var fullscreen: ({})
    function isFullscreen(name) { return fullscreen[name] === true }

    // закриті вікнами незалежно від налаштування паузи — тоді сніг падає з меншою частотою кадрів
    property var covered: ({})
    function isCovered(name) { return covered[name] === true }

    function refresh() { if (!q.running) q.running = true }

    Process {
        id: q
        command: ["sh", "-c", "hyprctl -j monitors; printf '\\036'; hyprctl -j clients"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = {}, fsOut = {}, covOut = {}
                try {
                    const parts = text.split("\u001e")
                    const mons = JSON.parse(parts[0]), cl = JSON.parse(parts[1])
                    for (const m of mons) {
                        const wsId = m.activeWorkspace.id
                        const sp = m.specialWorkspace ? m.specialWorkspace.id : 0
                        let area = 0, fs = false
                        for (const c of cl) {
                            if (!c.mapped || c.hidden) continue
                            const w = c.workspace.id
                            if (w !== wsId && !(sp && w === sp)) continue
                            if (c.fullscreen >= 2) {       // 1 — лише розгорнуте: єдине вікно на столі, шпалери видно по краях
                                fs = true; break }
                            // лише видима на цьому екрані частина вікна
                            const x0 = Math.max(c.at[0], m.x), y0 = Math.max(c.at[1], m.y)
                            const x1 = Math.min(c.at[0] + c.size[0], m.x + m.width), y1 = Math.min(c.at[1] + c.size[1], m.y + m.height)
                            if (x1 > x0 && y1 > y0) area += (x1 - x0) * (y1 - y0)
                        }
                        const cover = area / Math.max(1, m.width * m.height)
                        out[m.name] = fs || (cov.pauseCovered && cover >= cov.threshold)
                        fsOut[m.name] = fs
                        covOut[m.name] = fs || cover >= cov.threshold
                    }
                } catch (e) { }
                // нове значення — лише якщо щось змінилось (щоб не смикати прив'язки)
                if (JSON.stringify(out) !== JSON.stringify(cov.hidden)) cov.hidden = out
                if (JSON.stringify(fsOut) !== JSON.stringify(cov.fullscreen)) cov.fullscreen = fsOut
                if (JSON.stringify(covOut) !== JSON.stringify(cov.covered)) cov.covered = covOut
            }
        }
    }
    onPauseCoveredChanged: refresh()
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (/^(openwindow|closewindow|movewindow|movewindowv2|workspace|workspacev2|changefloatingmode|fullscreen|resizewindow|focusedmon|activespecial|activespecialv2|minimized)$/.test(ev.name))
                deb.restart()
        }
    }
    // невелика затримка: під час анімації відкриття/закриття вікна шпалери ще видно
    Timer { id: deb; interval: 250; onTriggered: cov.refresh() }
    Timer { interval: 10000; repeat: true; running: true; triggeredOnStart: true; onTriggered: cov.refresh() }
}
