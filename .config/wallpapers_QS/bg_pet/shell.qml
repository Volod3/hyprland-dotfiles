import Quickshell
import Quickshell.Io
import QtQuick

// Пет Voltix — Люмка. Команди — tools/pet (show hide toggle menu say "…" ask "…" timer 25 dance fly …); налаштування — pal.json, перечитуються самі.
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
    FileView { id: dress; path: Quickshell.shellPath("own/skin.json"); blockLoading: true; watchChanges: true; printErrors: false; onFileChanged: reload(); onLoaded: root.wear(); onLoadFailed: root.own = null }
    property var own: null
    function wear() { try { const o = JSON.parse(dress.text()); if (o.on) o.stamp = Date.now(); own = o.on ? o : null } catch (e) { own = null } }
    function tell() { if (ready) flag.setText((pal.present ? "on" : "away") + "\n") }

    Pal { id: pal; conf: root.conf; own: root.own; present: false; onPresentChanged: root.tell() }
    Component.onCompleted: { pal.present = String(flag.text() || "").trim() !== "away"; ready = true; tell() }

    IpcHandler {
        target: "pet"
        function appear(): void { pal.deed("show") }         // «show» у qs ipc — службове слово
        function toggle(): void { pal.deed("toggle") }
        function act(what: string): void { pal.deed(what) }
        function say(text: string): void { pal.deed("show"); pal.say(text) }
        function ask(text: string): void { pal.deed("show"); pal.ask(text) }
        function dress(): void { dress.reload() }
        function state(): string { return pal.present ? "on" : "away" }
    }
}
