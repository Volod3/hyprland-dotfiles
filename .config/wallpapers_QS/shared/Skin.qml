pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Матеріал поверхонь поточної теми: Glass і Liquid беруть звідси, з чого «зроблено» панелі.
//   0 — рідке скло (Небо) · 1 — матовий чорний із діодами (Nothing) · 2 — неонова трубка · 3 — зоряне скло · 4 — екран касетника · 5 — рожевий напій (Reflux)
Singleton {
    id: sk
    FileView { id: f; path: Quickshell.env("NSHELL_THEME") || Quickshell.env("HOME") + "/.config/wallpapers_QS/themes/current.json"; watchChanges: true; blockLoading: true; printErrors: false; onFileChanged: reload() }
    FileView { id: u; path: Quickshell.env("HOME") + "/.config/hypr/user-settings.json"; watchChanges: true; blockLoading: true; printErrors: false; onFileChanged: reload() }
    readonly property var t: { try { return JSON.parse(f.text()) } catch (e) { return ({}) } }
    readonly property bool on: { try { return JSON.parse(u.text())["fx.skin"] !== false } catch (e) { return true } }
    readonly property string id: t.id || "sky"
    readonly property real style: on ? Math.max(0, ["sky", "nothing", "neon", "mountains", "synthwave", "reflux"].indexOf(id)) : 0
    readonly property color c1: (t.palette || {}).accent || "#ffffff"
    readonly property color c2: (t.palette || {}).accent2 || "#ffffff"
}
