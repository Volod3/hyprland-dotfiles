import Quickshell
import Quickshell.Io
import QtQuick

// Пет Voltix — Мамбо. Кадри — cast/mambo/ (малює tools/pet-build з 3D-моделі в make/), голос — voices/mambo/.
// Базові налаштування — pal.json; поверх них — сторінка «Пет» у Win+I (pet.* у ~/.config/hypr/user-settings.json).
// Команди — tools/pet (show, hide, say "…", ask "…", timer 25, dance, cheer, sit…).
ShellRoot {
    id: root
    property var base: ({})
    property bool ready: false
    FileView {
        path: Quickshell.shellPath("pal.json"); blockLoading: true; watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.base = JSON.parse(text()) } catch (e) { console.warn("pal.json: " + e.message + " — лишаю попередні налаштування") } }
    }
    // on | away — сховану не показуємо й після перезапуску. Поки файл не прочитано, пет схований і нічого туди не пише
    FileView { id: flag; path: Quickshell.env("HOME") + "/.cache/voltix-pal"; blockLoading: true; printErrors: false; onLoaded: root.wake(false); onLoadFailed: root.wake(true) }
    function wake(missing) { if (ready) return; pal.present = missing || String(flag.text() || "").trim() !== "away"; ready = true }
    FileView { id: userFile; path: Quickshell.env("NSHELL_USER") || Quickshell.env("HOME") + "/.config/hypr/user-settings.json"; blockLoading: true; watchChanges: true; printErrors: false; onFileChanged: reload() }
    readonly property var user: { try { return JSON.parse(userFile.text()) } catch (e) { return ({}) } }
    function u(k, def) { const v = user["pet." + k]; return v === undefined ? def : v }

    // pal.json + те, що вибрано у Win+I
    readonly property var conf: {
        const c = JSON.parse(JSON.stringify(base || {})), g = (k) => c[k] = Object.assign({}, c[k] || {})
        g("roam"); g("windows"); g("desks"); g("music"); g("mind")
        c.height = Number(u("height", c.height || 200))
        c.volume = u("voice", true) ? Number(u("volume", Math.round((c.volume ?? 0.4) * 100))) / 100 : 0
        c.chatter = ({ often: [15, 60], normal: [30, 150], rare: [120, 480], never: [1e6, 1e6] })[u("chatter", "normal")] || c.chatter
        c.roam.on = u("roam", c.roam.on ?? true)
        const pace = ({ calm: [10, 40], normal: [3, 16], lively: [1.5, 7] })[u("pace", "normal")]; if (pace) c.roam.every = pace
        c.roam.fly = u("fly", true) ? (c.roam.fly ?? 0.3) : 0
        c.windows.climb = u("climb", c.windows.climb ?? true)
        c.desks.follow = u("desks", c.desks.follow ?? true)
        c.music.dance = u("dance", c.music.dance ?? true)
        c.music.titles = u("titles", c.music.titles ?? true)
        c.aboveFullscreen = u("above", c.aboveFullscreen ?? true)
        c.napAfter = Number(u("nap", 0)) * 60
        c.mind.on = u("mind", c.mind.on ?? true)
        return c
    }

    // ── Мамбо і голос ──
    FileView { id: look; path: Quickshell.shellPath("cast/mambo/skin.json"); blockLoading: true; watchChanges: true; printErrors: false; onFileChanged: reload() }
    FileView { id: voiceList; path: Quickshell.shellPath("voices/voices.json"); blockLoading: true; watchChanges: true; printErrors: false; onFileChanged: reload() }
    readonly property var skin: { try { return Object.assign(JSON.parse(look.text()), { dir: "cast/mambo/", stamp: Date.now() }) } catch (e) { return null } }
    readonly property var voices: { try { return JSON.parse(voiceList.text()) } catch (e) { return ({}) } }
    readonly property var sound: voices.mambo ? { dir: "voices/mambo/", takes: voices.mambo.takes } : null

    // ── під тему: колір, сяйво, яскравість, відтінок ──
    readonly property bool themed: u("themed", true)
    readonly property var looks: ({ sky: [0, 1, 0], nothing: [0.35, 0.97, 0], neon: [0.85, 1.03, 0.05], mountains: [0, 0.9, 0.1], synthwave: [0.65, 0.97, 0.08], reflux: [0.4, 1, 0.06] })
    readonly property var theme: themed ? looks[Skin.id] || looks.sky : [0, 1, 0]
    readonly property color accent: themed && Skin.id !== "sky" ? (Skin.id === "nothing" ? "#ffffff" : Skin.c1) : "#ffb36b"

    function tell() { if (ready) flag.setText((pal.present ? "on" : "away") + "\n") }

    Pal { id: pal; conf: root.conf; skin: root.skin; sound: root.sound; accent: root.accent; glow: root.theme[0]; shade: root.theme[1]; tint: root.theme[2]; present: false; onPresentChanged: root.tell() }
    Component.onCompleted: if (flag.loaded) wake(false)
    Timer { running: !root.ready; interval: 1500; onTriggered: { flag.reload(); if (flag.loaded) root.wake(false) } }

    IpcHandler {
        target: "pet"
        function appear(): void { pal.deed("show") }         // «show» у qs ipc — службове слово
        function toggle(): void { pal.deed("toggle") }
        function act(what: string): void { pal.deed(what) }
        function say(text: string): void { pal.deed("show"); pal.say(text) }
        function ask(text: string): void { pal.deed("show"); pal.ask(text) }
        function dress(): void { look.reload(); voiceList.reload() }
        function state(): string { return pal.present ? "on" : "away" }
        function doing(): string { return pal.mood + " " + Math.round(pal.px) + " " + Math.round(pal.py) }     // що робить і де стоїть (для перевірок)
    }
}
