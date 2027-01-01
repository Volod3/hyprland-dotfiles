import Quickshell
import QtQuick

// Голос пета: <dir>/<подія>-1.ogg, -2… (sound = { dir, takes } від shell.qml; null — мовчить).
// Щоб не тараторила: важливе (погладили, удар, таймер, розмова) звучить завжди, дрібниці (підняли, приземлилась,
// полетіла, муркоче) — зрідка й не частіше ніж раз на кілька секунд. Вигук обриває попередній, лише якщо він важливіший.
Scope {
    id: v
    property real volume: 0.4
    property var sound: null
    property real gap: 6                                    // секунд тиші між дрібними вигуками
    readonly property var rank: ({ timer: 3, hello: 2, ask: 2, giggle: 2, bump: 2, cheer: 2, oops: 2, pick: 1, whee: 1, yawn: 1, drop: 0, land: 0, flutter: 0, hum: 0 })
    readonly property var chance: ({ pick: 0.5, whee: 0.6, yawn: 0.7, drop: 0.3, land: 0.4, flutter: 0.2 })
    property string last: ""
    property real until: 0                                  // до якого часу ще звучить попередній вигук
    property int now: -1                                    // його вага
    property real lastAt: 0
    property var proc: null
    Component { id: once; ProcessOnce {} }
    function play(what, k) {
        const n = sound && sound.takes ? sound.takes[what] : 0; if (!n || volume <= 0) return
        const t = Date.now(), r = rank[what] ?? 1
        if (t < until && r <= now) return
        if (r < 2 && (t - lastAt < gap * 1000 || Math.random() > (chance[what] ?? 1))) return
        let f = what + "-" + (1 + Math.floor(Math.random() * n))
        if (f === last && n > 1) f = what + "-" + (Number(f.split("-")[1]) % n + 1)
        last = f; until = t + 1600; now = r; lastAt = t
        if (proc) proc.running = false
        proc = once.createObject(v, { command: ["pw-play", "--volume", String(volume * Math.min(1, k || 1)), Quickshell.shellPath(sound.dir + f + ".ogg")] })
        proc.running = true
    }
}
