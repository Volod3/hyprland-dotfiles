import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  «Зоряні гори»: небо — платівка. Схопи зорі й крути: вони обертаються довкола годинника й лишають сліди, як на довгій витримці,
//  а під рукою, мов під голкою, крутиться «Pulsewidth» — швидше, повільніше, назад. Відпустиш з розмаху — грає далі сама.
//  Подвійний клік — пустити, клік — зупинити. Затихло — за чверть хвилини небо повертається до звичайного.
//  У спокої не коштує нічого: ні кадрів, ні пам'яті. Дані — tools/themes/gen_sky.py, звук — tools/deck (нема уривка — грає власна мелодія теми).
// ═══════════════════════════════════════════════════════════════════
Item {
    id: sd
    required property var parallax
    readonly property var lay: parallax.layers[0] || ({})
    readonly property string dir: String(parallax.url(lay.file)).replace(/[^/]*$/, "")
    readonly property real lw: parallax.width + 2 * parallax.strength
    readonly property real lh: parallax.height + 2 * parallax.strength
    readonly property real k: Math.max(lw / 2040, lh / 1200)                              // картинка 2040×1200 заповнює шар
    readonly property point org: Qt.point((parallax.strength - (lw - 2040 * k) / 2) / k, (parallax.strength - (lh - 1200 * k) / 2) / k)
    readonly property point pole: Qt.point((1020 - org.x) * k, (350 - org.y) * k)          // полюс на екрані
    z: 0.1
    width: parallax.width; height: Math.min(parallax.height, (930 - org.y) * k)           // нижче — вже гори

    property real head: 0           // оберти
    property real tail: 0
    property real vel: 0            // обертів за секунду
    property real rate: 0           // швидкість музики
    property int motor: 0           // 1 / −1 — крутиться сама
    property real played: 0
    property bool held: false
    readonly property bool moving: held || motor !== 0 || Math.abs(vel) > 0.0004 || Math.abs(head - tail) > 0.0004
    readonly property bool other: Mpris.players.values.some(p => p.isPlaying)                // грає своя музика — небо крутиться мовчки
    readonly property real norm: 0.0833                                                      // 30° за секунду — рідна швидкість

    function wake() {
        rest.stop(); disc.active = true
        if (!other && !voice.running) voice.running = true
    }
    function send() { if (voice.running) voice.write("r " + (Math.abs(rate) < 0.01 ? 0 : rate).toFixed(3) + "\n") }
    function brake() { motor = 0 }
    onMovingChanged: if (!moving) { rate = 0; send(); rest.restart() }
    onOtherChanged: if (other) { voice.running = false; brake() }
    readonly property bool hid: parallax.paused
    onHidChanged: if (hid) { brake(); vel = 0; tail = head }

    Process {
        id: voice
        stdinEnabled: true
        readonly property string snd: Quickshell.env("HOME") + "/.config/wallpapers_QS/sounds/"
        command: [Quickshell.env("HOME") + "/.config/wallpapers_QS/tools/deck", "spin", snd + "custom/mountains/disc.ogg", snd + "original/mountains/disc.ogg", snd + "mountains/intro.ogg"]
    }
    // спершу зникає звук, потім — диск
    Timer { id: rest; interval: 14000; onTriggered: { voice.running = false; if (disc.item) disc.item.shown = false; gone.restart() } }
    Timer { id: gone; interval: 1800; onTriggered: if (!sd.moving) { disc.active = false; sd.head = 0; sd.tail = 0 } }

    FrameAnimation {
        running: sd.moving && !sd.hid
        property real sent: 9
        onTriggered: {
            const dt = Math.min(0.05, frameTime)
            if (!sd.held) {
                const want = sd.motor * sd.norm
                sd.vel += (want - sd.vel) * (1 - Math.exp(-dt / (sd.motor ? 0.75 : 0.42)))
                sd.rate += (sd.motor - sd.rate) * (1 - Math.exp(-dt / (sd.motor ? 0.40 : 0.36)))
                if (!sd.motor && Math.abs(sd.vel) < 0.0008) sd.vel = 0
                sd.head += sd.vel * dt
                if (sd.motor) { sd.played += dt; if (sd.played > 64) sd.brake() }              // двічі по колу — й досить
            } else {
                const d = ma.goal - sd.head, s = d * (1 - Math.exp(-dt / 0.035))                // рука: м'яко, без тремтіння
                sd.head += s
                sd.vel += (s / dt - sd.vel) * Math.min(1, dt / 0.06)
                sd.rate = sd.vel / (sd.norm * 2.2)
            }
            // слід: росте за рухом, а коли небо стало — втягується
            const L = sd.head - sd.tail, cap = 0.36
            if (Math.abs(L) > cap) sd.tail = sd.head - Math.sign(L) * cap
            if (!sd.held && !sd.motor && Math.abs(sd.vel) < 0.02) sd.tail += (sd.head - sd.tail) * (1 - Math.exp(-dt / 0.9))
            if (Math.abs(sd.head - sd.tail) < 0.0004 && !sd.vel) sd.tail = sd.head
            const r = Math.abs(sd.rate) < 0.01 ? 0 : sd.rate
            if (Math.abs(r - sent) > 0.012 || (r === 0) !== (sent === 0)) { sent = r; sd.send() }
        }
    }

    Loader {
        id: disc
        active: false; anchors.fill: parent
        sourceComponent: Item {
            property bool shown: true
            readonly property bool ready: st.status === Image.Ready && gl.status === Image.Ready
            opacity: ready && shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: sd.moving ? 180 : 1500; easing.type: Easing.InOutQuad } }
            Image { id: st; source: sd.dir + "spin_stars.png"; visible: false; smooth: false; cache: false; asynchronous: true }
            Image { id: gl; source: sd.dir + "spin_glow.png"; visible: false; cache: false; asynchronous: true }
            ShaderEffect {
                anchors.fill: parent; blending: true
                property var stars: st; property var glow: gl
                property real k: sd.k; property size sz: Qt.size(width, height)
                property point org: sd.org; property point pole: Qt.point(1020, 350)
                property real head: sd.head; property real tail: sd.tail; property real unit: 0.193214
                property real spin: Math.min(1, Math.abs(sd.vel) / sd.norm); 
                fragmentShader: Qt.resolvedUrl("sky.frag.qsb")
            }
        }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        cursorShape: sd.held ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property real goal: 0
        property real was: 0
        property bool drag: false
        property point p0
        function ang(m) { return Math.atan2(m.y - sd.pole.y, m.x - sd.pole.x) / (2 * Math.PI) }
        onPressed: m => { p0 = Qt.point(m.x, m.y); was = ang(m); drag = false; goal = sd.head }
        onPositionChanged: m => {
            if (!drag) { if (Math.hypot(m.x - p0.x, m.y - p0.y) < 7) return; drag = true; was = ang(m); goal = sd.head; sd.motor = 0; sd.wake(); sd.held = true }
            let d = ang(m) - was; d -= Math.round(d); was = ang(m); goal += d
        }
        onReleased: end(true)
        onCanceled: end(false)
        function end(ok) {
            if (drag) { sd.held = false; drag = false; if (ok && Math.abs(sd.vel) > 0.045) { sd.motor = sd.vel > 0 ? 1 : -1; sd.played = 0 } }
            else if (sd.motor) sd.brake()
        }
        onDoubleClicked: if (!sd.motor && !drag) { sd.wake(); sd.motor = 1; sd.played = 0 }
    }
}
