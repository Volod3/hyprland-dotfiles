import Quickshell
import QtQuick

// Голос пета: <dir>/<подія>-1.ogg, -2… (sound = { dir, takes } від shell.qml; null — мовчить). Щоразу інший варіант; новий вигук обриває попередній.
Scope {
    id: v
    property real volume: 0.4
    property var sound: null
    property string last: ""
    property var proc: null
    Component { id: once; ProcessOnce {} }
    function play(what, k) {
        const n = sound && sound.takes ? sound.takes[what] : 0; if (!n || volume <= 0) return
        let f = what + "-" + (1 + Math.floor(Math.random() * n))
        if (f === last && n > 1) f = what + "-" + (Number(f.split("-")[1]) % n + 1)
        last = f
        if (proc) proc.running = false
        proc = once.createObject(v, { command: ["pw-play", "--volume", String(volume * (k || 1)), Quickshell.shellPath(sound.dir + f + ".ogg")] })
        proc.running = true
    }
}
