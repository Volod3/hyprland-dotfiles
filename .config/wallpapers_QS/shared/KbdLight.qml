import Quickshell
import Quickshell.Io
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Яскравість підсвітки клавіатури: стан і запис. Сам повзунок вкладає той, хто показує
//  (бокова панель — SideSlider, «Налаштування» → «Клавіатура» — SettingSlider), тож він такий самий, як сусідні.
//  Працює на будь-якому ПК: якщо підсвітки немає — висота 0 (розділ ховається). Колір і ефект клавіатури не чіпає.
// ═══════════════════════════════════════════════════════════════════
Item {
    id: kb
    property bool live: true                    // панель закрита — нічого не читаємо
    property string dev: ""
    property int maxB: 0
    property int cur: 0
    property double setAt: 0                    // щойно змінили самі — старе прочитане значення не повертає повзунок назад
    readonly property bool present: dev.length > 0 && maxB > 0

    readonly property Item body: children.length ? children[0] : null
    implicitHeight: present && body ? body.height : 0
    height: implicitHeight
    visible: present

    function refresh() { if (!probe.running) probe.running = true }
    function setLevel(v) {
        const n = Math.max(0, Math.min(maxB, Math.round(v)))
        setAt = Date.now()
        if (n === cur) return
        cur = n
        Quickshell.execDetached(["brightnessctl", "-q", "-d", dev, "set", String(n)])
    }
    Component.onCompleted: refresh()
    onLiveChanged: if (live) refresh()

    Process {
        id: probe
        command: ["sh", "-c", "d=$(ls -d /sys/class/leds/*kbd_backlight* 2>/dev/null | head -n1); [ -n \"$d\" ] && echo \"$(basename $d) $(cat $d/max_brightness)\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split(" ")
                kb.maxB = p.length === 2 ? Number(p[1]) : 0; kb.dev = p.length === 2 ? p[0] : ""
                lev.reload()
            }
        }
    }
    // яскравість могли змінити клавішами Fn — підтягувати, поки видно (читаємо файл, без запуску програм)
    FileView {
        id: lev
        path: kb.dev.length ? "/sys/class/leds/" + kb.dev + "/brightness" : ""
        blockLoading: true; printErrors: false
        onLoaded: { const n = Number(text()); if (!isNaN(n) && Date.now() - kb.setAt > 700) kb.cur = n }
    }
    Timer { interval: 500; repeat: true; running: kb.live && kb.present; onTriggered: lev.reload() }
}
