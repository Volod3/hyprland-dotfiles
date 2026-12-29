pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  S — токени дизайну: кольори поточної теми, шрифти, радіуси, тривалості. Єдине місце, де це задається.
//  Кольори пише tools/theme у themes/current.json; змінюються наживо.
// ═══════════════════════════════════════════════════════════════════
Singleton {
    id: s
    readonly property string home: Quickshell.env("HOME")
    readonly property string qs: home + "/.config/wallpapers_QS"
    readonly property string tools: qs + "/tools"

    FileView { id: tf; path: Quickshell.env("NSHELL_THEME") || s.qs + "/themes/current.json"; watchChanges: true; blockLoading: true; onFileChanged: reload() }
    FileView { id: uf; path: s.home + "/.config/hypr/user-settings.json"; watchChanges: true; blockLoading: true; printErrors: false; onFileChanged: reload() }
    readonly property var theme: { try { return JSON.parse(tf.text()) } catch (e) { return ({}) } }
    readonly property var user: { try { return JSON.parse(uf.text()) } catch (e) { return ({}) } }
    readonly property var p: theme.palette || ({})
    readonly property string themeId: theme.id || "nothing"

    // ── кольори ──
    readonly property color bg: p.bg || "#000000"
    readonly property color accent: p.accent || "#ffffff"
    readonly property color accent2: p.accent2 || "#d71921"
    readonly property color text: p.text || "#f4f4f4"
    readonly property color sub: p.sub || "#8c8c8c"
    readonly property color warn: p.warn || "#ff4d4f"
    readonly property color good: p.good || "#f4f4f4"
    readonly property color onAccent: p.onAccent || "#000000"
    readonly property color border: p.border || "#ffffff"
    readonly property color red: p.signal || "#d71921"          // сигнальна крапка — одна на весь інтерфейс
    readonly property color accentSoft: accent                  // без градієнтів: обидва кінці однакові
    readonly property color accent2Soft: accent
    // поверхні: тло → картка → наведення (непрозорі — блюр під ними не потрібен)
    readonly property color card: Qt.tint(bg, a(border, 0.075))
    readonly property color cardHi: Qt.tint(bg, a(border, 0.14))
    readonly property color line: Qt.tint(bg, a(border, 0.13))
    function a(c, k) { return Qt.rgba(c.r, c.g, c.b, k) }

    // ── шрифти ──
    readonly property string sans: "Inter"
    readonly property string dot: "Handjet"                     // крапковий, з кирилицею
    readonly property string digits: "Doto"                     // крапковий для цифр
    readonly property string icon: "JetBrainsMono Nerd Font"
    readonly property var dotAxes: ({ "ELSH": 2, "ELGR": 1 })   // елемент — кружечок

    // ── розміри й рух ──
    readonly property int r: 26
    readonly property int rCard: 18
    readonly property int gap: 10
    readonly property int barH: 34
    readonly property int top: 46                               // відступ вікон від верху (під панеллю)
    readonly property int fast: 110
    readonly property int mid: 190
}
