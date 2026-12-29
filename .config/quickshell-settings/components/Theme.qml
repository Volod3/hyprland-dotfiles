pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Палітра застосунку — береться з поточної теми робочого столу (~/.config/wallpapers_QS/themes/current.json,
// пише tools/theme; перемикання — Pause або сторінка «Теми»). Змінюється наживо.
QtObject {
    id: th
    property FileView _f: FileView {
        path: Quickshell.env("HOME") + "/.config/wallpapers_QS/themes/current.json"
        watchChanges: true
        blockLoading: true
        onFileChanged: reload()
    }
    readonly property var _p: { try { return JSON.parse(_f.text()).palette || ({}) } catch (e) { return ({}) } }
    readonly property color _bg: _p.bg || "#12141c"
    readonly property string name: { try { return JSON.parse(_f.text()).name || "" } catch (e) { return "" } }

    readonly property color bg0: Qt.darker(_bg, 1.0)
    readonly property color bg1: _bg
    readonly property color panel: glass ? a(text, 0.055) : Qt.tint(_bg, Qt.rgba(1, 1, 1, 0.05))
    readonly property color panelHi: glass ? a(text, 0.12) : Qt.tint(_bg, Qt.rgba(1, 1, 1, 0.09))
    readonly property color panelSoft: glass ? a(text, 0.09) : Qt.tint(_bg, Qt.rgba(1, 1, 1, 0.07))
    readonly property color accent: _p.accent || "#8cc8ff"
    readonly property color accent2: _p.accent2 || "#f2b8d4"
    readonly property color accentDeep: Qt.darker(accent, 1.9)
    readonly property color text: _p.text || "#e8ecf4"
    readonly property color textDim: Qt.tint(_p.sub || "#a7b0c2", Qt.rgba(1, 1, 1, 0.12))
    readonly property color textMute: _p.sub || "#717a8e"
    readonly property color danger: _p.warn || "#ff7096"
    readonly property color ok: _p.good || "#7ef0c0"
    readonly property color stroke: a(text, 0.13)
    readonly property color strokeSoft: a(text, 0.08)

    property FileView _u: FileView { path: Quickshell.env("HOME") + "/.config/hypr/user-settings.json"; watchChanges: true; blockLoading: true; printErrors: false; onFileChanged: reload() }
    readonly property var _ui: { try { return JSON.parse(_u.text()) } catch (e) { return ({}) } }
    readonly property string mono: _ui["ui.font"] || "Onest"        // текст (назва лишилась історична)
    readonly property real textK: (Number(_ui["ui.text"]) || 100) / 100
    function px(n) { return Math.round(n * textK) }
    readonly property string icon: "JetBrainsMono Nerd Font"
    readonly property string dot: _ui["ui.font_head"] === undefined ? "Handjet" : _ui["ui.font_head"] || mono       // заголовки: типово крапковий
    readonly property bool glass: _ui["ui.glass"] !== false
    function a(c, k) { return Qt.rgba(c.r, c.g, c.b, k) }
    readonly property int radius: 18
    readonly property int radiusSm: 10
}
