import Quickshell
import Quickshell.Io
import QtQuick

// Розмова: усю роботу робить mind.py (модель працює локально через Ollama), сюди приходять рядки JSON.
Scope {
    id: m
    property var conf: ({})
    readonly property bool on: !!conf.mind && conf.mind.on !== false
    readonly property alias busy: job.running
    property bool speaking: false
    property string text: ""
    signal started()
    signal words(string text, bool end)
    signal deed(string what)
    function ask(q) { if (!on) return words(Tr.t("Розмова вимкнена в налаштуваннях пета"), true); job.running = false; text = ""; job.command = ["python3", "-B", Quickshell.shellPath("mind.py"), "ask", q, Tr.english]; job.running = true; started() }
    function note(t) { if (on) Quickshell.execDetached(["python3", "-B", Quickshell.shellPath("mind.py"), "note", t]) }
    function forget() { Quickshell.execDetached(["python3", "-B", Quickshell.shellPath("mind.py"), "forget"]) }
    Process {
        id: job
        stdout: SplitParser {
            onRead: line => {
                let o; try { o = JSON.parse(line) } catch (e) { return }
                if (o.add) { m.speaking = true; m.text += o.add; m.words(m.text, false) }
                if (o.wait) m.words(o.wait, false)
                if (o.deed) m.deed(o.deed)
                if (o.end !== undefined) { m.text = o.end; m.words(o.end, true); still.restart() }
            }
        }
        onExited: code => { if (code > 0) m.words("Ollama?", true); if (!still.running) m.speaking = false }
    }
    Timer { id: still; interval: 1200; onTriggered: m.speaking = false }
}
