import Quickshell
import Quickshell.Services.Mpris
import QtQuick

// settings.json -> lyrics
// karaoke for one
Item {
    id: root

    required property var cfg
    required property var parallax

    function opt(g, k, d) {
        const o = g === "" ? cfg : cfg[g];
        return (o !== undefined && o !== null && o[k] !== undefined) ? o[k] : d;
    }

    function tint(c, a) {
        const col = Qt.color(c);
        return Qt.rgba(col.r, col.g, col.b, a);
    }

    property real areaW: opt("", "width", 1000)
    property real areaH: opt("", "height", 400)
    readonly property bool centered: opt("", "anchor", "top-left") === "center"

    property var ignore: opt("source", "ignore", [])
    property bool hideWhenPaused: opt("source", "hideWhenPaused", false)

    property string server: String(opt("fetch", "server", "https://lrclib.net")).replace(/\/+$/, "")
    property int fetchTimeoutMs: opt("fetch", "timeoutMs", 8000)
    property real durTol: opt("fetch", "durationTolerance", 5)
    property bool preferSynced: opt("fetch", "preferSynced", true)
    property bool cleanOn: opt("fetch", "cleanTitle", true)
    property int retryMs: opt("fetch", "retryMs", 15000)
    property int debounceMs: opt("fetch", "debounceMs", 350)

    property real offsetMs: opt("sync", "offsetMs", 0)
    property int syncPollMs: Math.max(100, opt("sync", "pollMs", 1000))
    property int tickMs: Math.max(16, opt("sync", "tickMs", 50))

    property string plainMode: opt("plain", "mode", "estimate")
    property bool plainHighlight: opt("plain", "highlight", true)
    property real plainIntro: opt("plain", "introFrac", 0.06)
    property real plainOutro: opt("plain", "outroFrac", 0.08)
    property real plainPause: opt("plain", "pauseWeight", 14)
    property int hintMs: opt("plain", "hintMs", 4000)

    property string layoutMode: opt("layout", "mode", "list")
    property real posFrac: opt("layout", "position", 0.5)
    property real padding: opt("layout", "padding", 0)
    property int visibleLines: opt("layout", "visibleLines", 4)
    property real fadeStep: opt("layout", "fadeStep", 0.18)
    property real minAlpha: opt("layout", "minAlpha", 0.12)
    property real pastAlpha: opt("layout", "pastAlpha", 0.7)

    property string fontFamily: opt("text", "fontFamily", "")
    property int fontSize: opt("text", "size", 30)
    property bool fontBold: opt("text", "bold", true)
    property bool fontItalic: opt("text", "italic", false)
    property real letterSpacing: opt("text", "letterSpacing", 0)
    property string alignKey: opt("text", "align", "center")
    property real lineSpacing: opt("text", "lineSpacing", 14)
    property real currentScale: opt("text", "currentScale", 1.15)
    property string styleKey: opt("text", "style", "outline")
    property string styleColorStr: opt("text", "styleColor", "#000000")
    property real styleAlpha: opt("text", "styleAlpha", 0.6)

    property int lineSize: opt("line", "size", 44)
    property bool lineShowNext: opt("line", "showNext", true)
    property real lineNextAlpha: opt("line", "nextAlpha", 0.35)
    property real lineNextScale: opt("line", "nextScale", 0.7)

    property string cText: opt("colors", "text", "#ffffff")
    property real aText: opt("colors", "textAlpha", 0.55)
    property string cCur: opt("colors", "current", "#ffffff")
    property real aCur: opt("colors", "currentAlpha", 1.0)
    property string cNotice: opt("colors", "notice", "#ffffff")
    property real aNotice: opt("colors", "noticeAlpha", 0.8)

    property string cBg: opt("background", "color", "#16223d")
    property real aBg: opt("background", "alpha", 0.0)
    property string cBorder: opt("background", "border", "#8fa4d4")
    property real aBorder: opt("background", "borderAlpha", 0.3)
    property real borderWidth: opt("background", "borderWidth", 1)
    property real bgRadius: opt("background", "radius", 28)

    property int noticeShowMs: opt("notice", "showMs", 4000)
    property int noticeSize: opt("notice", "size", 22)
    property bool showLoading: opt("notice", "showLoading", false)
    property string tNotFound: opt("texts", "notFound", "No lyrics for this one")
    property string tInstrumental: opt("texts", "instrumental", "♪ Instrumental ♪")
    property string tError: opt("texts", "error", "Couldn't load the lyrics")
    property string tLoading: opt("texts", "loading", "Looking for lyrics…")
    property string tHint: opt("texts", "plainHint", "Lyrics are not synced, timing is a guess")
    property string tInterlude: opt("texts", "interlude", "♪")

    property bool animOn: opt("animation", "enabled", true)
    property int fadeMs: animOn ? opt("animation", "fadeMs", 400) : 0
    property int scrollMs: animOn ? opt("animation", "scrollMs", 500) : 0
    property int scaleMs: animOn ? opt("animation", "scaleMs", 250) : 0
    property int colorMs: animOn ? opt("animation", "colorMs", 250) : 0
    property int lineChangeMs: animOn ? opt("animation", "lineChangeMs", 240) : 0
    property real slidePx: opt("animation", "slidePx", 24)

    z: parallax.zOf(cfg)
    readonly property real depth: parallax.depthOf(cfg)
    visible: frameOpacity > 0.001

    width: root.areaW
    height: root.areaH
    x: opt("", "x", 0) - (centered ? areaW / 2 : 0)
    y: opt("", "y", 0) - (centered ? areaH / 2 : 0)
    transform: Translate { x: root.parallax.dx(root.depth); y: root.parallax.dy(root.depth) }

    property var player: null
    property string status: "idle"
    property var lines: []
    property int curIdx: -1
    property string trackKey: ""
    property int retries: 0
    property var cacheMap: ({})
    property var titleKeys: []
    property var artistKeys: []

    readonly property string pTitle: player ? (player.trackTitle || "") : ""
    readonly property string pArtist: player ? (player.trackArtist || "") : ""
    readonly property real pLength: player ? (player.length || 0) : 0
    readonly property bool playingNow: player !== null && player.playbackState === MprisPlaybackState.Playing

    readonly property bool contentActive: player !== null && (status === "synced" || status === "estimated")
                                          && lines.length > 0 && (playingNow || !hideWhenPaused)
    readonly property bool noticeActive: player !== null && noticeOn
    readonly property bool hintActive: player !== null && hintOn && contentActive
    property real frameOpacity: (contentActive || noticeActive) ? 1 : 0
    Behavior on frameOpacity { NumberAnimation { duration: root.fadeMs } }

    property bool noticeOn: false
    property string noticeText: ""
    property bool hintOn: false

    function isIgnored(p) {
        if (!p || !ignore || typeof ignore.length !== "number" || ignore.length === 0) return false;
        const name = ((p.dbusName || "") + " " + (p.identity || "")).toLowerCase();
        for (let i = 0; i < ignore.length; i++)
            if (name.indexOf(String(ignore[i]).toLowerCase()) !== -1) return true;
        return false;
    }

    function isGenericTitle(p) {
        const t = norm(p.trackTitle);
        if (t === "") return true;
        if (t === "youtube" || t === "youtubemusic" || t === "chrome" || t === "googlechrome") return true;
        return t === norm(p.identity);
    }

    function pick() {
        const ps = Mpris.players.values;
        let best = null;
        let bestScore = -1e9;
        for (let i = 0; i < ps.length; i++) {
            const p = ps[i];
            if (isIgnored(p)) continue;
            let s = 0;
            if (p.playbackState === MprisPlaybackState.Playing) s += 100;
            else if (p.playbackState === MprisPlaybackState.Paused) s += 10;
            else continue;
            const generic = isGenericTitle(p);
            if (generic) s -= 40;
            if (p.trackArtist) s += 4;
            if (p.trackArtUrl) s += 2;
            if ((p.length || 0) > 0) s += 1;
            if (p === root.player && !generic) s += 6;
            if (s > bestScore) { best = p; bestScore = s; }
        }
        return best;
    }

    Timer {
        interval: 600
        repeat: true
        running: true
        onTriggered: {
            const p = root.pick();
            if (p !== root.player) root.player = p;
        }
    }

    onPlayerChanged: { metaTimer.restart(); resync(); }
    onPTitleChanged: metaTimer.restart()
    onPArtistChanged: metaTimer.restart()
    onPLengthChanged: metaTimer.restart()

    Timer {
        id: metaTimer
        interval: root.debounceMs
        onTriggered: {
            const key = root.pTitle === "" ? "" : (root.pArtist + "|" + root.pTitle + "|" + (root.pLength > 0 ? Math.round(root.pLength) : 0));
            if (key !== root.trackKey) root.newTrack(key);
        }
    }

    function newTrack(key) {
        abortFetch();
        trackKey = key;
        noticeTimer.stop();
        retryTimer.stop();
        hintTimer.stop();
        noticeOn = false;
        hintOn = false;
        retries = 0;
        scrollSmooth = false;
        lines = [];
        curIdx = -1;
        status = "idle";
        if (key === "") return;

        const hit = cacheMap[key];
        if (hit) { applyResult(hit); return; }

        status = "loading";
        if (showLoading) showNotice("loading");
        startFetch();
    }

    property int gen: 0
    property var xhr: null
    property var queue: []
    property int qIndex: 0

    function norm(s) {
        return String(s || "").toLowerCase().replace(/[\s\.,!?'"’`~\-_()\[\]{}:;\/\\|&+*]+/g, "");
    }

    function cleanTitle(t) {
        let s = String(t || "");
        if (cleanOn) {
            s = s.replace(/\s*[\(\[\{][^\)\]\}]*[\)\]\}]\s*/g, " ");
            s = s.replace(/\s+-\s+(remaster(ed)?|live|radio edit|official|lyrics?|audio|video)\b.*$/i, "");
        }
        s = s.replace(/\s+/g, " ").trim();
        return s !== "" ? s : String(t || "").trim();
    }

    function cleanArtist(a) {
        let s = String(a || "");
        s = s.replace(/\s*-\s*topic$/i, "").replace(/vevo$/i, "").replace(/\s*official$/i, "");
        return s.replace(/\s+/g, " ").trim();
    }

    function firstArtist(a) {
        return String(a || "").split(/\s*(?:,|;|&|\sfeat\.?\s|\sft\.?\s)\s*/i)[0].trim();
    }

    function buildQueries() {
        const t = cleanTitle(pTitle);
        const a = cleanArtist(pArtist);
        const a1 = firstArtist(a);
        const S = server + "/api/search?";
        const qs = [];
        const tk = [norm(t)];
        const ak = [norm(a), norm(a1)];
        function add(u) { if (qs.indexOf(u) === -1) qs.push(u); }

        if (a !== "") add(S + "track_name=" + encodeURIComponent(t) + "&artist_name=" + encodeURIComponent(a));
        if (a1 !== "" && a1 !== a) add(S + "track_name=" + encodeURIComponent(t) + "&artist_name=" + encodeURIComponent(a1));
        if (a !== "") add(S + "q=" + encodeURIComponent(a + " " + t));

        const dash = t.indexOf(" - ");
        if (dash > 0) {
            const left = t.slice(0, dash).trim();
            const right = t.slice(dash + 3).trim();
            tk.push(norm(right));
            ak.push(norm(left));
            add(S + "track_name=" + encodeURIComponent(right) + "&artist_name=" + encodeURIComponent(left));
        }
        add(S + "q=" + encodeURIComponent(t));
        if (cleanOn && String(pTitle).trim() !== t) add(S + "q=" + encodeURIComponent(String(pTitle).trim()));

        titleKeys = tk;
        artistKeys = ak;
        return qs;
    }

    function titleOk(name) {
        const n = norm(name);
        if (n.length < 2) return false;
        for (let i = 0; i < titleKeys.length; i++) {
            const k = titleKeys[i];
            if (k !== "" && (n.indexOf(k) !== -1 || k.indexOf(n) !== -1)) return true;
        }
        return false;
    }

    function artistOk(name) {
        const n = norm(name);
        if (n === "") return false;
        for (let i = 0; i < artistKeys.length; i++) {
            const k = artistKeys[i];
            if (k !== "" && (n.indexOf(k) !== -1 || k.indexOf(n) !== -1)) return true;
        }
        return false;
    }

    function hasText(v) { return typeof v === "string" && v.trim() !== ""; }

    function chooseBest(arr) {
        if (!arr || typeof arr.length !== "number") return null;
        const len = pLength;
        let best = null;
        let bestRank = 1e9;
        for (let i = 0; i < arr.length; i++) {
            const r = arr[i];
            if (!r || !titleOk(r.trackName)) continue;
            const known = len > 0 && r.duration > 0;
            const d = known ? Math.abs(r.duration - len) : 0;
            if (known && d > durTol) continue;
            const sync = hasText(r.syncedLyrics);
            const plain = hasText(r.plainLyrics);
            if (!sync && !plain && r.instrumental !== true) continue;
            let rank = d * 10 + (artistOk(r.artistName) ? 0 : 5);
            if (preferSynced && !sync) rank += 1000;
            if (!sync && !plain) rank += 500;
            if (rank < bestRank) { best = r; bestRank = rank; }
        }
        return best;
    }

    function abortFetch() {
        gen++;
        if (xhr) {
            const x = xhr;
            xhr = null;
            try { x.abort(); } catch (e) { }
        }
    }

    function startFetch() {
        abortFetch();
        queue = buildQueries();
        qIndex = 0;
        runQuery(gen);
    }

    function runQuery(g) {
        if (g !== gen) return;
        if (qIndex >= queue.length) { finishWith(null); return; }

        const x = new XMLHttpRequest();
        xhr = x;
        x.timeout = fetchTimeoutMs;
        x.onreadystatechange = function () {
            if (x.readyState !== 4) return;
            if (g !== gen) return;
            xhr = null;
            if (x.status === 200) {
                let arr = null;
                try { arr = JSON.parse(x.responseText); } catch (e) { arr = null; }
                const r = chooseBest(arr);
                if (r) { finishWith(r); return; }
                qIndex++;
                runQuery(g);
            } else if (x.status === 0 || x.status >= 500) {
                networkFail();
            } else {
                qIndex++;
                runQuery(g);
            }
        };
        x.open("GET", queue[qIndex]);
        x.setRequestHeader("Lrclib-Client", "parallax-wallpaper (quickshell)");
        x.send();
    }

    function networkFail() {
        status = "error";
        lines = [];
        showNotice("error");
        if (retryMs > 0 && retries < 3) retryTimer.restart();
    }

    Timer {
        id: retryTimer
        interval: Math.max(1000, root.retryMs)
        onTriggered: {
            if (root.status !== "error") return;
            root.retries++;
            root.status = "loading";
            root.startFetch();
        }
    }

    function remember(res) {
        if (Object.keys(cacheMap).length > 80) cacheMap = ({});
        cacheMap[trackKey] = res;
    }

    function finishWith(r) {
        let res = { kind: "none" };
        if (r) {
            if (hasText(r.syncedLyrics)) {
                const parsed = parseLrc(r.syncedLyrics);
                if (parsed.length > 0) res = { kind: "synced", lines: parsed };
            }
            if (res.kind === "none" && hasText(r.plainLyrics)) {
                const pl = parsePlain(r.plainLyrics);
                if (pl.length > 0) res = { kind: "plain", plain: pl };
            }
            if (res.kind === "none" && r.instrumental === true) res = { kind: "instrumental" };
        }
        remember(res);
        applyResult(res);
    }

    function parseLrc(text) {
        const out = [];
        let off = 0;
        const rows = String(text).split(/\r?\n/);
        for (let i = 0; i < rows.length; i++) {
            const row = rows[i];
            const mo = /^\s*\[offset:\s*([+-]?\d+)\s*\]/i.exec(row);
            if (mo) { off = parseInt(mo[1], 10) / 1000; continue; }

            const lead = /^\s*((?:\[\d{1,3}:\d{1,2}(?:[.:]\d{1,3})?\]\s*)+)/.exec(row);
            if (!lead) continue;
            const s = row.slice(lead[0].length).replace(/<\d{1,3}:\d{1,2}(?:[.:]\d{1,3})?>/g, "").trim();

            const re = /\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]/g;
            let m;
            while ((m = re.exec(lead[1])) !== null) {
                const frac = m[3] ? parseInt(m[3], 10) / Math.pow(10, m[3].length) : 0;
                out.push({ t: parseInt(m[1], 10) * 60 + parseInt(m[2], 10) + frac - off, s: s, gap: false });
            }
        }
        out.sort(function (a, b) { return a.t - b.t; });
        return out;
    }

    function parsePlain(text) {
        const rows = String(text).split(/\r?\n/);
        const out = [];
        for (let i = 0; i < rows.length; i++) {
            const s = rows[i].trim();
            if (s === "") {
                if (out.length > 0 && !out[out.length - 1].gap) out.push({ s: "", gap: true });
            } else {
                out.push({ s: s, gap: false });
            }
        }
        while (out.length > 0 && out[out.length - 1].gap) out.pop();
        return out;
    }

    function estimateTimes(pl, len) {
        const w = [];
        let total = 0;
        for (let i = 0; i < pl.length; i++) {
            const wt = pl[i].gap ? plainPause : Math.max(6, pl[i].s.length);
            w.push(wt);
            total += wt;
        }
        const start = len * plainIntro;
        const span = Math.max(1, len * (1 - plainIntro - plainOutro));
        const out = [];
        let acc = 0;
        for (let i = 0; i < pl.length; i++) {
            out.push({ t: start + span * acc / total, s: pl[i].s, gap: pl[i].gap });
            acc += w[i];
        }
        return out;
    }

    property bool scrollSmooth: false
    Timer {
        id: smoothTimer
        interval: 120
        onTriggered: root.scrollSmooth = true
    }

    function setLines(arr, st) {
        scrollSmooth = false;
        lines = arr;
        status = st;
        resync();
        updateIdx();
        smoothTimer.restart();
    }

    function applyResult(res) {
        noticeTimer.stop();
        noticeOn = false;
        hintOn = false;

        if (res.kind === "synced") {
            setLines(res.lines, "synced");
        } else if (res.kind === "plain" && plainMode === "estimate" && pLength > 0) {
            setLines(estimateTimes(res.plain, pLength), "estimated");
            if (tHint !== "") {
                hintOn = true;
                if (hintMs > 0) hintTimer.restart();
            }
        } else if (res.kind === "instrumental") {
            lines = [];
            status = "instrumental";
            showNotice("instrumental");
        } else {
            lines = [];
            status = "none";
            showNotice("none");
        }
    }

    function showNotice(kind) {
        const map = { none: tNotFound, instrumental: tInstrumental, error: tError, loading: tLoading };
        noticeText = map[kind] || "";
        noticeOn = noticeText !== "";
        if (kind !== "loading" && noticeShowMs > 0) noticeTimer.restart();
        else noticeTimer.stop();
    }

    Timer {
        id: noticeTimer
        interval: Math.max(100, root.noticeShowMs)
        onTriggered: root.noticeOn = false
    }
    Timer {
        id: hintTimer
        interval: Math.max(100, root.hintMs)
        onTriggered: root.hintOn = false
    }

    property real anchorPos: 0
    property double anchorAt: 0

    function resync() {
        if (!player) return;
        anchorPos = player.position || 0;
        anchorAt = Date.now();
    }

    function currentTime() {
        let t = anchorPos;
        if (playingNow) t += (Date.now() - anchorAt) / 1000;
        return t + offsetMs / 1000;
    }

    function updateIdx() {
        const n = lines.length;
        if (n === 0) { if (curIdx !== -1) curIdx = -1; return; }
        const t = currentTime();
        let lo = 0;
        let hi = n - 1;
        let r = -1;
        while (lo <= hi) {
            const m = (lo + hi) >> 1;
            if (lines[m].t <= t) { r = m; lo = m + 1; } else hi = m - 1;
        }
        while (r >= 0 && lines[r].gap) r--;
        if (r !== curIdx) curIdx = r;
    }

    Connections {
        target: root.player
        ignoreUnknownSignals: true
        function onPositionChanged() { root.resync(); root.updateIdx(); }
        function onPlaybackStateChanged() { if (root.player) root.player.positionChanged(); }
    }

    Timer {
        interval: root.syncPollMs
        repeat: true
        running: root.playingNow && root.lines.length > 0
        onTriggered: root.player.positionChanged()
    }
    Timer {
        interval: root.tickMs
        repeat: true
        running: root.playingNow && root.lines.length > 0
        onTriggered: root.updateIdx()
    }

    function dispText(l) {
        if (!l) return "";
        if (l.s !== "") return l.s;
        return l.gap ? "" : tInterlude;
    }

    function lineOpacity(i) {
        if (status === "estimated" && !plainHighlight) return 1;
        const d = i - curIdx;
        const ad = Math.abs(d);
        if (ad === 0) return 1;
        if (ad > visibleLines) return 0;
        let o = Math.max(minAlpha, 1 - fadeStep * ad);
        if (d < 0) o *= pastAlpha;
        return o;
    }

    readonly property int textStyleEnum: styleKey === "outline" ? Text.Outline
        : (styleKey === "raised" ? Text.Raised : (styleKey === "sunken" ? Text.Sunken : Text.Normal))
    readonly property int hAlign: alignKey === "left" ? Text.AlignLeft : (alignKey === "right" ? Text.AlignRight : Text.AlignHCenter)
    readonly property int originKey: alignKey === "left" ? Item.Left : (alignKey === "right" ? Item.Right : Item.Center)
    readonly property real gapHeight: fontSize * 0.7

    Rectangle {
        anchors.fill: parent
        radius: root.bgRadius
        color: root.tint(root.cBg, root.aBg)
        border.color: root.tint(root.cBorder, root.aBorder)
        border.width: root.borderWidth
        opacity: root.frameOpacity
        visible: root.aBg > 0 || root.aBorder > 0 && root.borderWidth > 0
    }

    Item {
        id: contentArea
        anchors.fill: parent
        anchors.margins: root.padding

        readonly property real viewW: width
        readonly property real viewH: height

        Item {
            id: listView
            anchors.fill: parent
            clip: true
            visible: root.layoutMode !== "line"
            opacity: root.contentActive ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: root.fadeMs } }

            property var itemRefs: ({})
            property int refsVersion: 0
            function reg(i, it) { itemRefs[i] = it; refsVersion++; }
            function unreg(i, it) { if (itemRefs[i] === it) delete itemRefs[i]; refsVersion++; }

            readonly property Item anchorItem: {
                listView.refsVersion;
                return listView.itemRefs[Math.max(0, root.curIdx)] || null;
            }
            readonly property real targetScroll: anchorItem
                ? (height * root.posFrac - (anchorItem.y + anchorItem.height / 2))
                : height * root.posFrac

            property real scrollY: targetScroll
            Behavior on scrollY {
                enabled: root.scrollSmooth
                NumberAnimation { duration: root.scrollMs; easing.type: Easing.OutCubic }
            }

            Column {
                id: col
                width: parent.width
                y: listView.scrollY
                spacing: root.lineSpacing

                Repeater {
                    model: root.layoutMode !== "line" ? root.lines.length : 0

                    delegate: Item {
                        id: ln

                        required property int index
                        readonly property var ld: root.lines[index]
                        readonly property string shown: root.dispText(ld)
                        readonly property bool isCur: index === root.curIdx

                        width: col.width
                        height: shown === "" ? root.gapHeight : txt.implicitHeight

                        Component.onCompleted: listView.reg(index, ln)
                        Component.onDestruction: listView.unreg(index, ln)

                        Text {
                            id: txt
                            width: ln.width / Math.max(1, root.currentScale)
                            x: root.alignKey === "left" ? 0 : (root.alignKey === "right" ? ln.width - width : (ln.width - width) / 2)
                            text: ln.shown
                            wrapMode: Text.WordWrap
                            horizontalAlignment: root.hAlign
                            font.family: root.fontFamily || Qt.application.font.family
                            font.pixelSize: root.fontSize
                            font.bold: root.fontBold
                            font.italic: root.fontItalic
                            font.letterSpacing: root.letterSpacing
                            style: root.textStyleEnum
                            styleColor: root.tint(root.styleColorStr, root.styleAlpha)
                            color: (ln.isCur || (root.status === "estimated" && !root.plainHighlight))
                                   ? root.tint(ln.isCur ? root.cCur : root.cText, ln.isCur ? root.aCur : root.aText)
                                   : root.tint(root.cText, root.aText)
                            opacity: root.lineOpacity(ln.index)
                            scale: ln.isCur ? root.currentScale : 1
                            transformOrigin: root.originKey

                            Behavior on color { ColorAnimation { duration: root.colorMs } }
                            Behavior on opacity { NumberAnimation { duration: root.colorMs } }
                            Behavior on scale { NumberAnimation { duration: root.scaleMs; easing.type: Easing.OutBack } }
                        }
                    }
                }
            }
        }

        Item {
            id: lineView
            anchors.fill: parent
            visible: root.layoutMode === "line"
            opacity: root.contentActive ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: root.fadeMs } }

            property int shownIdx: -1
            property real chOpacity: 1
            property real chShift: 0

            readonly property var curLine: shownIdx >= 0 ? root.lines[shownIdx] : null
            readonly property var nextLine: (shownIdx + 1 >= 0 && shownIdx + 1 < root.lines.length) ? root.lines[shownIdx + 1] : null

            Connections {
                target: root
                function onCurIdxChanged() { if (lineView.visible) lineAnim.restart(); }
                function onLinesChanged() { lineAnim.stop(); lineView.shownIdx = -1; lineView.chOpacity = 1; lineView.chShift = 0; }
            }

            SequentialAnimation {
                id: lineAnim
                ParallelAnimation {
                    NumberAnimation { target: lineView; property: "chOpacity"; to: 0; duration: root.lineChangeMs; easing.type: Easing.InCubic }
                    NumberAnimation { target: lineView; property: "chShift"; to: -root.slidePx; duration: root.lineChangeMs; easing.type: Easing.InCubic }
                }
                ScriptAction { script: { lineView.shownIdx = root.curIdx; lineView.chShift = root.slidePx; } }
                ParallelAnimation {
                    NumberAnimation { target: lineView; property: "chOpacity"; to: 1; duration: root.lineChangeMs; easing.type: Easing.OutCubic }
                    NumberAnimation { target: lineView; property: "chShift"; to: 0; duration: root.lineChangeMs; easing.type: Easing.OutCubic }
                }
            }

            Item {
                id: lineBox
                width: parent.width
                height: curText.height
                y: parent.height * root.posFrac - height / 2
                opacity: lineView.chOpacity
                transform: Translate { y: lineView.chShift }

                Text {
                    id: curText
                    width: parent.width
                    text: root.dispText(lineView.curLine)
                    wrapMode: Text.WordWrap
                    horizontalAlignment: root.hAlign
                    font.family: root.fontFamily || Qt.application.font.family
                    font.pixelSize: root.lineSize
                    font.bold: root.fontBold
                    font.italic: root.fontItalic
                    font.letterSpacing: root.letterSpacing
                    style: root.textStyleEnum
                    styleColor: root.tint(root.styleColorStr, root.styleAlpha)
                    color: root.tint(root.cCur, root.aCur)
                }

                Text {
                    id: nextText
                    visible: root.lineShowNext
                    y: curText.height + root.lineSpacing
                    width: parent.width
                    text: root.dispText(lineView.nextLine)
                    wrapMode: Text.WordWrap
                    horizontalAlignment: root.hAlign
                    font.family: root.fontFamily || Qt.application.font.family
                    font.pixelSize: root.lineSize * root.lineNextScale
                    font.bold: root.fontBold
                    font.italic: root.fontItalic
                    font.letterSpacing: root.letterSpacing
                    style: root.textStyleEnum
                    styleColor: root.tint(root.styleColorStr, root.styleAlpha)
                    color: root.tint(root.cText, root.lineNextAlpha)
                }
            }
        }

        Text {
            id: noticeLabel
            width: parent.width
            y: parent.height * root.posFrac - height / 2
            text: root.noticeText
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            font.family: root.fontFamily || Qt.application.font.family
            font.pixelSize: root.noticeSize
            font.bold: root.fontBold
            style: root.textStyleEnum
            styleColor: root.tint(root.styleColorStr, root.styleAlpha)
            color: root.tint(root.cNotice, root.aNotice)
            opacity: root.noticeActive ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: root.fadeMs } }
        }

        Text {
            id: hintLabel
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: parent.width
            text: root.tHint
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            font.family: root.fontFamily || Qt.application.font.family
            font.pixelSize: Math.max(10, root.noticeSize * 0.65)
            style: root.textStyleEnum
            styleColor: root.tint(root.styleColorStr, root.styleAlpha)
            color: root.tint(root.cNotice, root.aNotice * 0.8)
            opacity: root.hintActive ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: root.fadeMs } }
        }
    }

    Component.onCompleted: {
        player = pick();
        metaTimer.restart();
    }
}
