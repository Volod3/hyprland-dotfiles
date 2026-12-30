pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Останні прочитані значення й списки — спільні для всіх сторінок і збережені в ~/.cache:
// сторінка відкривається одразу заповненою, без «Завантаження…», а свіже підтягується непомітно.
QtObject {
    id: s
    property var v: ({})
    property var lists: ({})           // themes / monitors / cursors / layouts
    property FileView _c: FileView { path: Quickshell.env("HOME") + "/.cache/nshell-settings.json"; blockLoading: true; printErrors: false; atomicWrites: true }
    property Timer _t: Timer { interval: 1500; onTriggered: s._c.setText(JSON.stringify({ lang: Tr.lang, v: s.v, lists: s.lists })) }
    Component.onCompleted: { try { const j = JSON.parse(_c.text()); if ((j.lang || "uk") !== Tr.lang) return; lists = j.lists || ({}); v = j.v || ({}) } catch (e) {} }
    function put(vals) { v = vals; _t.restart() }
    function putList(k, l) { const o = Object.assign({}, lists); o[k] = l; lists = o; _t.restart() }
}
