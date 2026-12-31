pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Вигляд поточної теми: матеріал поверхонь і шрифти. Його читають панель, вікна, бокова панель, налаштування й екран блокування.
// style:  0 — рідке скло (Небо) · 1 — матовий чорний із діодами (Nothing) · 2 — неонова трубка · 3 — зоряне скло · 4 — екран касетника · 5 — рожевий напій (Reflux)
Singleton {
    id: sk
    FileView { id: f; path: Quickshell.env("NSHELL_THEME") || Quickshell.env("HOME") + "/.config/wallpapers_QS/themes/current.json"; watchChanges: true; blockLoading: true; printErrors: false; onFileChanged: reload() }
    FileView { id: us; path: Quickshell.env("NSHELL_USER") || Quickshell.env("HOME") + "/.config/hypr/user-settings.json"; watchChanges: true; blockLoading: true; printErrors: false; onFileChanged: reload() }
    readonly property var t: { try { return JSON.parse(f.text()) } catch (e) { return ({}) } }
    readonly property var user: { try { return JSON.parse(us.text()) } catch (e) { return ({}) } }
    readonly property bool on: user["fx.skin"] !== false
    readonly property string id: t.id || "sky"
    readonly property real style: on ? Math.max(0, ["sky", "nothing", "neon", "mountains", "synthwave", "reflux"].indexOf(id)) : 0
    readonly property color c1: (t.palette || {}).accent || "#ffffff"
    readonly property color c2: (t.palette || {}).accent2 || "#ffffff"

    // ── шрифти теми: b — текст, h — заголовки, n — цифри годинника; k — множник кегля, щоб усі виглядали однаково великими ──
    readonly property var book: ({
        "sky":       { b: "Nunito", bk: 1.06, h: "Nunito", hk: 1.06, hw: Font.ExtraBold, n: "Nunito", nk: 0.90, nw: Font.ExtraBold },
        "nothing":   { b: "Geist Mono", bk: 0.92, h: "Handjet", hk: 1.36, hw: Font.Medium, n: "Doto", nk: 1, nw: Font.Black },
        "neon":      { b: "Exo 2", bk: 1.02, h: "Jura", hk: 1.04, hw: Font.Bold, n: "Tektur", nk: 0.82, nw: Font.DemiBold },
        "mountains": { b: "Montserrat", bk: 0.95, h: "Montserrat", hk: 0.95, hw: Font.Bold, n: "Montserrat Alternates", nk: 0.80, nw: Font.DemiBold },
        "synthwave": { b: "Play", bk: 1, h: "Russo One", hk: 0.95, hw: Font.Normal, n: "Russo One", nk: 0.82, nw: Font.Normal },
        "reflux":    { b: "Fira Sans Condensed", bk: 1.08, h: "Oswald", hk: 1.02, hw: Font.Medium, n: "Risque", nk: 1.05, nw: Font.Normal }
    })
    readonly property var own: book[id] || book.sky
    function themed(k) { const v = user[k]; return v === undefined || v === "theme" }      // "theme" — шрифт обирає тема (Win+I → «Шрифти й панель»)
    readonly property real textK: (Number(user["ui.text"]) || 100) / 100

    readonly property bool bOwn: themed("ui.font")
    readonly property string sans: bOwn ? own.b : user["ui.font"] || "Geologica"
    readonly property real sansK: bOwn ? own.bk : 1
    readonly property bool hOwn: themed("ui.font_head")
    readonly property string head: hOwn ? own.h : user["ui.font_head"] || sans
    readonly property real headK: hOwn ? own.hk : head === "Handjet" ? 1.36 : head === "Unbounded" ? 0.82 : head === sans ? sansK : 1
    readonly property int headW: hOwn ? own.hw : head === "Handjet" ? Font.Medium : Font.DemiBold
    readonly property var headAxes: head === "Handjet" ? ({ "ELSH": 2, "ELGR": 1 }) : ({})
    readonly property bool nOwn: themed("ui.font_digits")
    readonly property string num: nOwn ? own.n : user["ui.font_digits"] || sans
    readonly property real numK: nOwn ? own.nk : num === "Doto" ? 1 : num === "Unbounded" ? 0.68 : 0.84
    readonly property int numW: nOwn ? own.nw : num === "Doto" ? Font.Black : Font.DemiBold
    function px(n) { return Math.round(n * textK * sansK) }      // текст
    function hx(n) { return Math.round(n * textK * headK) }      // заголовок такої самої висоти
}
