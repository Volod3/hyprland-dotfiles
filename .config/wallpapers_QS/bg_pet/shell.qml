import Quickshell
import Quickshell.Io
import QtQuick

// Пет Voltix. Персонажі — cast/<хто>/ (малює tools/pet-build з 3D-моделей у make/), голоси — voices/<хто>/,
// свій вигляд із картинок — own/ (tools/pet skin ФАЙЛ). Вибір — wear.json; команди — tools/pet (cast, voice, show, hide, say "…", ask "…", timer 25, dance…).
ShellRoot {
    id: root
    property var conf: ({})
    property bool ready: false
    FileView {
        path: Quickshell.shellPath("pal.json"); blockLoading: true; watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.conf = JSON.parse(text()) } catch (e) { console.warn("pal.json: " + e.message + " — лишаю попередні налаштування") } }
    }
    FileView { id: flag; path: Quickshell.env("HOME") + "/.cache/voltix-pal"; blockLoading: true; printErrors: false }      // on | away — сховану не показуємо й після перезапуску

    // ── хто і яким голосом ──
    FileView { id: wearing; path: Quickshell.shellPath("wear.json"); blockLoading: true; watchChanges: true; printErrors: false; onFileChanged: reload() }
    FileView { id: built; path: Quickshell.shellPath("cast/index.json"); blockLoading: true; watchChanges: true; printErrors: false; onFileChanged: reload() }
    FileView { id: voiceList; path: Quickshell.shellPath("voices/voices.json"); blockLoading: true; watchChanges: true; printErrors: false; onFileChanged: reload() }
    readonly property var wear: { try { return JSON.parse(wearing.text()) } catch (e) { return ({}) } }
    readonly property var cast: { try { return JSON.parse(built.text()) } catch (e) { return [] } }          // зібрані персонажі
    readonly property var voices: { try { return JSON.parse(voiceList.text()) } catch (e) { return ({}) } }
    property var ownSkin: null
    FileView { id: dress; path: Quickshell.shellPath("own/skin.json"); blockLoading: true; watchChanges: true; printErrors: false; onFileChanged: reload(); onLoaded: root.readOwn(); onLoadFailed: root.ownSkin = null }
    function readOwn() { try { const o = JSON.parse(dress.text()); ownSkin = o.on ? o : null } catch (e) { ownSkin = null } }
    readonly property var people: cast.concat(ownSkin ? ["own"] : [])
    readonly property string who: people.indexOf(wear.cast) >= 0 ? wear.cast : people.length ? people[0] : ""
    FileView { id: look; path: root.who && root.who !== "own" ? Quickshell.shellPath("cast/" + root.who + "/skin.json") : ""; blockLoading: true; watchChanges: true; printErrors: false; onFileChanged: reload() }
    readonly property var skin: {
        if (who === "own") return ownSkin ? Object.assign({}, ownSkin, { dir: "own/", stamp: Date.now() }) : null
        try { const o = JSON.parse(look.text()); return Object.assign(o, { dir: "cast/" + who + "/", stamp: Date.now() }) } catch (e) { return null }
    }
    readonly property var tongues: Object.keys(voices).concat(ownSkin && ownSkin.sounds ? ["own"] : [], ["off"])
    readonly property string voice: tongues.indexOf(wear.voice) >= 0 ? wear.voice : voices[who] ? who : tongues[0]
    readonly property var sound: voice === "off" ? null : voice === "own" ? { dir: "own/sounds/", takes: ownSkin.sounds }
                                 : voices[voice] ? { dir: "voices/" + voice + "/", takes: voices[voice].takes } : null
    function nameOf(id) {
        if (id === "off") return Tr.t("без голосу")
        if (id === "own") return Tr.t("свій")
        const v = voices[id]; return v ? (v.names || {})[Tr.lang] || v.name : id
    }
    // вибір: «next» — наступний, або ім'я; персонаж тягне за собою свій голос
    function choose(kind, arg) {
        const list = kind === "cast" ? people : tongues, cur = kind === "cast" ? who : voice
        if (!list.length) return pal.say(Tr.t("Персонажі ще не зібрані: tools/pet-build"))
        const id = arg && arg !== "next" ? arg : list[(list.indexOf(cur) + 1) % list.length]
        if (list.indexOf(id) < 0) return pal.say(Tr.t("Нема такого") + ": " + id)
        const w = Object.assign({}, wear); w[kind] = id
        if (kind === "cast") w.voice = voices[id] ? id : id === "own" && ownSkin && ownSkin.sounds ? "own" : w.voice
        wearing.setText(JSON.stringify(w) + "\n")
        if (kind === "voice") pal.say(Tr.t("Голос") + ": " + nameOf(id), 2200)
    }
    function tell() { if (ready) flag.setText((pal.present ? "on" : "away") + "\n") }

    Pal { id: pal; conf: root.conf; skin: root.skin; sound: root.sound; present: false; onPresentChanged: root.tell(); onChange: (kind, arg) => root.choose(kind, arg) }
    Component.onCompleted: { pal.present = String(flag.text() || "").trim() !== "away"; ready = true; tell() }

    IpcHandler {
        target: "pet"
        function appear(): void { pal.deed("show") }         // «show» у qs ipc — службове слово
        function toggle(): void { pal.deed("toggle") }
        function act(what: string): void { pal.deed(what) }
        function say(text: string): void { pal.deed("show"); pal.say(text) }
        function ask(text: string): void { pal.deed("show"); pal.ask(text) }
        function dress(): void { dress.reload(); built.reload(); look.reload(); voiceList.reload() }
        function state(): string { return pal.present ? "on" : "away" }
        function worn(): string { return root.who + " " + root.voice + " | " + root.people.join(",") + " | " + root.tongues.join(",") }
    }
}
