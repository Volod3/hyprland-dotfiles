import Quickshell
import QtQuick

// Голос Люмки: sounds/<подія>-1.ogg, -2… (складає tools/themes/sfx_pal.py). Щоразу інший варіант; новий вигук обриває попередній.
Scope {
    id: v
    property real volume: 0.4
    property var own: null                                  // свій вигляд зі своїми звуками (own/sounds, кількість — у skin.json)
    readonly property var mine: ({ hello: 3, pick: 4, drop: 3, whee: 3, land: 3, giggle: 4, hum: 4, ask: 3, yawn: 2, burst: 1, gather: 1, timer: 1, flutter: 2 })
    readonly property var takes: own && own.sounds ? own.sounds : mine
    readonly property string dir: own && own.sounds ? "own/sounds/" : "sounds/"
    property string last: ""
    property var proc: null
    Component { id: once; ProcessOnce {} }
    function play(what, k) {
        const n = takes[what]; if (!n || volume <= 0) return
        let f = what + "-" + (1 + Math.floor(Math.random() * n))
        if (f === last && n > 1) f = what + "-" + (Number(f.split("-")[1]) % n + 1)
        last = f
        if (proc) proc.running = false
        proc = once.createObject(v, { command: ["pw-play", "--volume", String(volume * (k || 1)), Quickshell.shellPath(dir + f + ".ogg")] })
        proc.running = true
    }
}
