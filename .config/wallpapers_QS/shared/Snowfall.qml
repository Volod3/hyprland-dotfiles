import QtQuick
import Quickshell.Services.UPower

// ═══════════════════════════════════════════════════════════════════
//  Снігопад (зимовий режим): дрібний далекий, середній і кришталики, що кружляють. Усе чітке — без розмитих плям.
//  Snowfall { anchors.fill: parent; active: tc.winter; amount: tc.snow }   мишу не чіпає.
//  Такт власний (48 кадрів/с на екрані 144 Гц — рівно кожен третій, тож без тремтіння): рух лишається плавним, а екран перемальовується вдвічі рідше —
//  відеокарта вільна для вікон та анімацій. Дрібні сніжинки падають купками по кілька штук (рухається одна купка, а не кожна).
// ═══════════════════════════════════════════════════════════════════
Item {
    id: root
    property bool active: false
    property real amount: 0.6          // 0..1
    property bool drift: true          // замет унизу
    property bool paused: false        // шпалери закриті вікнами / повноекранна програма — сніг замирає
    property bool slow: false          // стіл закритий вікнами, сніг видно лише в проміжках — вистачить ~30 кадрів/с
    enabled: false
    opacity: active ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 1500 } }

    property real t: 0                 // секунди снігопаду
    readonly property real k: amount * width / 1920
    function rnd(a, b) { return a + Math.random() * (b - a) }

    // f: { x, y — місце; v — швидкість; a, w, p — гойдання; h — висота; r, rv — обертання }
    function spawn(f, first) {
        f.x = rnd(-60, root.width + 20)
        f.y = first ? rnd(-f.h, root.height) : -f.h - rnd(0, 60)
        f.p = rnd(0, 6.283)
    }
    function fall(rep, dt) {
        for (let i = 0; i < rep.count; i++) {
            const it = rep.itemAt(i)
            if (!it) continue
            const f = it.f
            f.y += f.v * dt
            f.x += f.v * 0.05 * dt                                      // легкий косий вітер
            if (f.y > root.height) root.spawn(f, false)
            it.x = f.x + f.a * Math.sin(root.t * f.w + f.p)
            it.y = f.y
            if (f.rv) it.rotation = f.r = (f.r + f.rv * dt) % 360
        }
    }
    // розмір екрана стає відомим трохи згодом — тоді розсипати сніг по всій висоті (а не рядком згори)
    function scatter() { for (const rep of [farR, midR, cryR]) for (let i = 0; i < rep.count; i++) { const it = rep.itemAt(i); if (it && it.f) spawn(it.f, true) } }
    onHeightChanged: scatter()
    onWidthChanged: scatter()

    function step(dt) { root.t += dt; fall(farR, dt); fall(midR, dt); fall(cryR, dt) }
    FrameAnimation {
        property real acc: 0
        // підлаштування під пристрій: якщо відеочіп не встигає за екраном, сніг малюється через кадр (або через два),
        // а щойно з'явиться запас — знову кожен. avg — згладжений час кадру.
        property real avg: 0
        // екран швидший за 100 Гц: сніжинка за кадр проходить пів пікселя, тож малюємо через кадр (72 замість 144) — око різниці не бачить,
        // а Hyprland удвічі рідше складає весь екран заново
        readonly property int base: (root.Screen.refreshRate || 60) > 100 ? 2 : 1
        property int each: base
        onBaseChanged: each = base
        property int n: 0
        property real wait: 0
        readonly property real want: 1 / Math.max(50, root.Screen.refreshRate || 60)
        running: root.visible && !root.paused && !root.slow
        onRunningChanged: { avg = 0; wait = 0 }
        onTriggered: {
            const ft = Math.min(0.1, frameTime)
            avg = avg ? avg + (ft - avg) * 0.02 : ft; wait += ft
            if (wait > 1.5 && avg > want * 1.45 && each < base + 2) { each++; wait = 0; avg = 0 }
            else if (wait > 20 && avg < want * 1.12 && each > base) { each--; wait = 0; avg = 0 }
            acc += ft
            if (++n % each) return
            if (UPower.onBattery && acc < 0.0185) return      // від мережі — кожен кадр екрана (144 Гц чи скільки є), від батареї — до ~50
            root.step(acc)
            acc = 0
        }
    }
    Timer {
        property double last: 0
        interval: 41; repeat: true
        running: root.visible && !root.paused && root.slow
        onRunningChanged: last = Date.now()
        onTriggered: { const n = Date.now(); root.step(Math.max(0, Math.min(0.1, (n - last) / 1000))); last = n }
    }
    component Bunch: Item {            // купка дрібних сніжинок
        property var f: null
        property int n: 6
        property real box: 280
        property real r0: 1
        property real r1: 1.6
        function make(v0, v1, a) { f = { x: 0, y: 0, v: root.rnd(v0, v1), a: root.rnd(a * 0.5, a), w: root.rnd(0.35, 0.8), p: 0, h: box, r: 0, rv: 0 }; root.spawn(f, true) }
        Repeater {
            model: parent.n
            Rectangle {
                x: root.rnd(0, parent.box); y: root.rnd(0, parent.box)
                width: root.rnd(parent.r0, parent.r1) * 2; height: width; radius: width / 2
                color: "#ffffff"; antialiasing: true
            }
        }
    }
    Item { opacity: 0.5
        Repeater { id: farR; model: Math.round(52 * root.k); Bunch { n: 8; box: 300; r0: 0.8; r1: 1.5; Component.onCompleted: make(38, 56, 16) } } }
    Item { opacity: 0.85
        Repeater { id: midR; model: Math.round(52 * root.k); Bunch { n: 4; box: 260; r0: 1.5; r1: 2.6; Component.onCompleted: make(56, 84, 24) } } }
    Repeater {
        id: cryR
        model: Math.round(66 * root.k)
        Image {
            required property int index
            property var f: null
            source: "flake_c" + (index % 3 + 1) + ".png"
            width: root.rnd(18, 31); height: width; smooth: true; mipmap: true; opacity: 0.94
            Component.onCompleted: { f = { x: 0, y: 0, v: root.rnd(70, 106), a: root.rnd(10, 30), w: root.rnd(0.35, 0.75), p: 0, h: 40, r: root.rnd(0, 360), rv: root.rnd(-28, 28) }; root.spawn(f, true) }
        }
    }

    // ── замет унизу: поволі наростає (4 хв) ──
    Item {
        id: driftH
        readonly property real u: Math.min(1, root.t / 240)
        readonly property real h: root.drift ? Math.round(46 * u * (2 - u) * 4) / 4 : 0
    }
    // намальовано ОДИН раз (повна висота); «наростання» — просто виїзд знизу (GPU, без перемальовування)
    Item {
        visible: root.drift && driftH.h > 0.5
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        height: 66
        clip: true
        Canvas {
            id: driftCv
            width: parent.width; height: 66
            y: 66 - (driftH.h + 20)
            renderTarget: Canvas.Image
            onWidthChanged: requestPaint()
            Component.onCompleted: requestPaint()
            onPaint: {
                const c = getContext("2d"); c.reset()
                const W = width, H = height, h = 46
                c.beginPath(); c.moveTo(0, H)
                const n = 9
                for (let i = 0; i <= n; i++) {
                    const x = W * i / n
                    const y = 20 + (h - h * (0.55 + 0.45 * Math.sin(i * 1.7 + 0.6) * Math.sin(i * 0.9 + 2.1)))
                    if (i === 0) c.lineTo(x, y)
                    else { const px = W * (i - 0.5) / n; c.quadraticCurveTo(px, y - h * 0.25, x, y) }
                }
                c.lineTo(W, H); c.closePath()
                const g = c.createLinearGradient(0, 10, 0, H)
                g.addColorStop(0, "rgba(255,255,255,0.95)")
                g.addColorStop(0.5, "rgba(232,241,255,0.9)")
                g.addColorStop(1, "rgba(185,205,238,0.85)")
                c.fillStyle = g
                c.shadowColor = "rgba(140,180,255,0.4)"; c.shadowBlur = 8
                c.fill()
            }
        }
    }
}
