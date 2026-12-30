pragma Singleton
import Quickshell
import Quickshell.Services.Mpris
import QtQuick

// Які плеєри показувати. Одне правило для бокової панелі, вікна звуку, тем і предметів на столі.
//   list — без дублів і привидів, той, що грає, — перший;   any — чим керувати (і після довгої паузи);   busy — щось грає
// Привиди:  playerctld — дзеркало чужого плеєра, лишається після закриття програми;  plasma-browser-integration — «висить» без браузера;
//           зупинене чи догране зникає за 2 с (між піснями картка не блимає), пауза — за pauseMin хвилин.
// Дублі:    один ролик YouTube браузер віддає двома джерелами, часом без тривалості чи з назвою «YouTube».
Singleton {
    id: md
    property real pauseMin: 5
    property var list: []
    readonly property var real: Mpris.players.values.filter(p => p && !isMirror(p))
    readonly property var any: (list[0] && list[0].isPlaying ? list[0] : real.find(p => p.isPlaying && !dead(p))) || list[0] || real.find(p => p.playbackState === MprisPlaybackState.Paused && !dead(p)) || null
    readonly property bool busy: real.some(p => p.isPlaying && !dead(p))

    function tag(p) { return ((p.dbusName || "") + " " + (p.identity || "")).toLowerCase() }
    function isMirror(p) { return (p.dbusName || "").indexOf("MediaPlayer2.playerctld") >= 0 }
    function isPlasma(p) { return !!p && (p.dbusName || "").indexOf("plasma-browser-integration") >= 0 }
    function isBrowser(p) { return isPlasma(p) || /chrom|firefox|brave|vivaldi|opera|edge|zen|librewolf/.test(tag(p)) }
    function dead(p) { return isPlasma(p) && !Mpris.players.values.some(q => q && !isPlasma(q) && !isMirror(q) && isBrowser(q) && (q.isPlaying || !p.isPlaying)) }

    // назва без «(154) » на початку й « - YouTube» в кінці
    function titleOf(p) { return p ? String(p.trackTitle || "").replace(/^\(\d+\)\s*/, "").replace(/\s+[-–—]\s+(YouTube Music|YouTube|SoundCloud|Spotify)$/i, "").trim() : "" }
    function len(p) { return p.lengthSupported && p.length > 0 ? p.length : 0 }      // без тривалості Quickshell віддає в length не нуль
    function same(a, b) {
        const la = len(a), lb = len(b), known = la > 0 && lb > 0
        if (known && Math.abs(la - lb) > 2) return false
        const x = titleOf(a).toLowerCase(), y = titleOf(b).toLowerCase(), web = isBrowser(a) && isBrowser(b)
        if (x && x === y) return true
        if (x && y && Math.min(x.length, y.length) >= 8 && (known || web) && (x.indexOf(y) >= 0 || y.indexOf(x) >= 0)) return true
        return web && known && a.isPlaying === b.isPlaying && Math.abs(a.position - b.position) <= 3
    }
    function artOf(p) {
        if (!p) return ""
        if (p.trackArtUrl) return p.trackArtUrl
        const tw = real.filter(q => q !== p && same(p, q)), a = tw.find(q => q.trackArtUrl)
        if (a) return a.trackArtUrl
        for (const q of [p].concat(tw)) {
            let u = ""
            try { u = String((q.metadata || {})["xesam:url"] || "") } catch (e) {}
            const m = u.match(/(?:youtube\.com\/watch\?v=|youtu\.be\/)([\w-]{11})/)
            if (m) return "https://i.ytimg.com/vi/" + m[1] + "/hqdefault.jpg"
        }
        return ""
    }

    property var _quiet: ({})          // dbusName → коли замовк (0 — ще не грав)
    function refresh() {
        const now = Date.now(), seen = {}, live = []
        let next = Infinity
        for (const p of real) {
            const k = p.dbusName
            if (p.isPlaying) seen[k] = -1
            else seen[k] = _quiet[k] === -1 || (_quiet[k] === undefined && p.playbackState === MprisPlaybackState.Paused) ? now : (_quiet[k] || 0)
            if (dead(p)) continue
            if (!p.isPlaying) {
                const over = p.playbackState === MprisPlaybackState.Stopped || (len(p) > 0 && p.position >= len(p) - 0.7)
                const left = seen[k] + (over ? 2000 : pauseMin * 60000) - now
                if (left <= 0) continue
                next = Math.min(next, left)
            }
            live.push(p)
        }
        _quiet = seen
        const w = p => (p.isPlaying ? 8 : 0) + (p.trackArtist ? 2 : 0) + (p.trackArtUrl ? 1 : 0) + (isPlasma(p) ? 1 : 0)
        const out = []
        for (const p of live.map((p, i) => [w(p), -i, p]).sort((a, b) => b[0] - a[0] || b[1] - a[1]).map(x => x[2]))
            if (!out.some(q => same(p, q))) out.push(p)
        if (out.length !== list.length || out.some((p, i) => p !== list[i])) list = out          // той самий список не чіпаємо: картки не перебудовуються
        if (next < Infinity) { lapse.interval = next + 50; lapse.restart() } else lapse.stop()
    }
    Timer { id: lapse; onTriggered: md.refresh() }
    Timer { id: soon; interval: 120; onTriggered: md.refresh() }                                // назва, тривалість і стан приходять окремими сигналами
    onRealChanged: { if (list.some(p => real.indexOf(p) < 0)) refresh(); soon.restart() }      // плеєр закрився — одразу, без порожньої картки
    Component.onCompleted: soon.restart()
    Instantiator {
        model: Mpris.players
        delegate: Connections {
            required property var modelData
            target: modelData
            function onPlaybackStateChanged() { soon.restart() }
            function onTrackTitleChanged() { soon.restart() }
            function onTrackArtistChanged() { soon.restart() }
            function onLengthChanged() { soon.restart() }
        }
    }
}
