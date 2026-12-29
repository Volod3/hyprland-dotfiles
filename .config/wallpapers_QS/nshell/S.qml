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
    readonly property bool nothing: themeId === "nothing" && user["fx.skin"] !== false      // суворий вигляд Nothing: крапки, чорне, один червоний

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
    readonly property color red: p.signal || accent2            // сигнальна крапка (нове сповіщення, вибраний режим)
    readonly property color accentSoft: accent                  // без градієнтів: обидва кінці однакові
    readonly property color accent2Soft: accent
    readonly property color grad: themeId === "nothing" ? accent : Qt.tint(accent2, a(accent, 0.35))      // другий кінець переливу повзунків
    // поверхні: тло → картка → наведення (непрозорі — блюр під ними не потрібен)
    readonly property bool glass: user["ui.glass"] !== false    // напівпрозорі панелі, розмиття під ними робить Hyprland
    readonly property color panel: a(bg, glass ? 0.62 : 1)      // густина скла: далі темніше — читабельніше, менше — прозоріше
    readonly property color glassBar: a(bg, glass ? 0.50 : 1)
    readonly property color liquid: a(bg, glass ? 0.44 : 1)      // вікна з рідкого скла: на світлому тлі шейдер сам додає густини
    readonly property color card: glass ? a(text, 0.065) : Qt.tint(bg, a(text, 0.075))
    readonly property color cardHi: glass ? a(text, 0.13) : Qt.tint(bg, a(text, 0.14))
    readonly property color line: glass ? a(text, 0.12) : Qt.tint(bg, a(text, 0.13))
    function a(c, k) { return Qt.rgba(c.r, c.g, c.b, k) }

    // ── шрифти ──
    // вибір — Win+I → «Шрифти й панель» (ui.* у user-settings.json)
    readonly property string sans: user["ui.font"] || "Geologica"
    readonly property string dot: user["ui.font_head"] || (nothing ? "Handjet" : sans)      // заголовки вікон: типово як основний, у Nothing — крапкові
    readonly property string digits: user["ui.font_digits"] === undefined ? (themeId === "reflux" ? "Risque" : "Doto") : user["ui.font_digits"] || sans  // годинник
    readonly property real textK: (Number(user["ui.text"]) || 100) / 100
    function px(n) { return Math.round(n * textK) }
    function hpx(n) { return Math.round(n * textK * (dot === "Handjet" ? 1 : dot === "Unbounded" ? 0.66 : 0.78)) }     // Handjet вузький і дрібний — йому більший кегль
    readonly property string barFont: user["ui.font_bar"] || sans      // верхня панель: цифри однакової ширини (tnum) — нічого не їздить
    readonly property string icon: "JetBrainsMono Nerd Font"
    readonly property var dotAxes: dot === "Handjet" ? ({ "ELSH": 2, "ELGR": 1 }) : ({})

    // ── розміри й рух ──
    readonly property int r: 26
    readonly property int rCard: 18
    readonly property int gap: 10
    readonly property int barH: Math.max(30, Math.min(60, Number(user["ui.bar"]) || 42))
    readonly property real k: barH / 42                         // масштаб усього на панелі
    readonly property int top: barH + 10                        // вікна під панеллю
    readonly property int fast: 160
    readonly property int mid: 320
}
