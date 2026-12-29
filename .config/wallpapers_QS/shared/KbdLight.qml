import Quickshell
import Quickshell.Io
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Підсвітка клавіатури: стан і запис (яскравість; ефект і колір — asus-wmi, права дає power-perms.service). Сам повзунок вкладає той, хто показує
//  (бокова панель — SideSlider, «Налаштування» → «Клавіатура» — SettingSlider), тож він такий самий, як сусідні.
//  Працює на будь-якому ПК: якщо підсвітки немає — висота 0 (розділ ховається). Кнопки ефектів — KbdFx.qml.
// ═══════════════════════════════════════════════════════════════════
Item {
    id: kb
    property bool live: true                    // панель закрита — нічого не читаємо
    property string dev: ""
    property int maxB: 0
    property int cur: 0
    property bool rgb: false                    // ноутбук уміє кольори
    property int mode: 0                        // 0 статично · 1 дихання · 2 веселка · 3 пульс
    property string rgbColor: "8cc8ff"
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
    // Діоди світять яскравіше й блідіше за екран: пастельний колір на них майже білий. Той самий відтінок — насичений і з поправкою яскравості
    function led(hex) {
        const q = Qt.color("#" + hex), s = q.hsvSaturation
        if (s < 0.06) return [255, 255, 255]
        const v = Qt.hsva(q.hsvHue, 1 - Math.pow(1 - s, 5), 1, 1)
        return [v.r, v.g, v.b].map(x => Math.round(255 * Math.pow(x, 1.4)))
    }
    function setFx(m, c) {
        mode = m; rgbColor = c; setAt = Date.now()
        if (cur === 0) setLevel(Math.max(1, Math.round(maxB / 2)))      // вибрав ефект — значить, хоче світла
        const l = led(c)
        // asus-wmi: «1 (зберегти в прошивці) режим R G B швидкість»
        Quickshell.execDetached(["sh", "-c", 'echo "1 $1 $2 $3 $4 1" > "/sys/class/leds/$5/kbd_rgb_mode"; printf \'{"mode": %d, "color": "%s"}\' "$1" "$6" > "$HOME/.cache/kbd-rgb.json"',
                                 "sh", String(m), String(l[0]), String(l[1]), String(l[2]), dev, c])
    }
    Component.onCompleted: refresh()
    onLiveChanged: if (live) refresh()

    Process {
        id: probe
        command: ["sh", "-c", "d=$(ls -d /sys/class/leds/*kbd_backlight* 2>/dev/null | head -n1); [ -n \"$d\" ] || exit 0; echo \"$(basename $d) $(cat $d/max_brightness) $([ -w $d/kbd_rgb_mode ] && echo rgb || echo no)\"; cat \"$HOME/.cache/kbd-rgb.json\" 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n"), p = l[0].split(" "), ok = p.length === 3
                kb.maxB = ok ? Number(p[1]) : 0; kb.dev = ok ? p[0] : ""; kb.rgb = ok && p[2] === "rgb"
                if (Date.now() - kb.setAt > 700) try { const st = JSON.parse(l.slice(1).join("\n")); kb.mode = st.mode; kb.rgbColor = st.color } catch (e) {}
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
