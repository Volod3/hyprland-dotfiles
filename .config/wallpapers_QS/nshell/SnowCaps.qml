import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Сніг на вікнах і замет унизу робочого столу (зимовий режим).
//  Кожна шапка — окрема вузька смужка над своїм вікном, тож екран не накриває зайвий шар.
//  Мишу ловить лише сам сніг; згріб — і клік знову проходить до вікна.
//  У грі та будь-чому на весь екран снігу немає зовсім (вікна-смужки знищуються).
//  Налаштування: Win+I → Теми → «Зимовий режим» (snow.* у user-settings.json, winter.* у themes/winter.json).
// ═══════════════════════════════════════════════════════════════════
Scope {
    id: sc
    ThemeColors { id: tc }
    readonly property real maxH: Math.max(4, Number(S.user["snow.max"]) || 20)
    readonly property real floorH: Math.max(10, Number(S.user["snow.floor_max"]) || 56)
    readonly property real minutes: Math.max(0.5, Number(S.user["snow.minutes"]) || 6)
    readonly property bool scoop: S.user["snow.scoop"] !== false
    readonly property var scr: Sh.screen
    readonly property var mon: Hyprland.monitors.values.find(m => scr && m.name === scr.name) || null
    readonly property bool eco: Stat.profile === "power-saver" && S.user["eco.snow"] !== false      // «Економія»: без снігу на вікнах і столі
    readonly property bool onWins: tc.winter && tc.winterWindows && !eco

    property var caps: ({})                 // адреса → { x, y, w, max, cuts }
    property var ids: []
    property bool busyMove: false           // вікна їдуть (стіл, відкриття) — сніг на мить зникає, щоб не висіти в повітрі
    property bool floating: false
    property bool game: false
    property bool boot: true                // вхід у сеанс / перезапуск оболонки: на вікнах, що вже відкриті, сніг є одразу
    Timer { interval: 9000; running: true; onTriggered: sc.boot = false }
    // під відкритою боковою панеллю сніг вікон відступає: дві шапки на одній висоті зливались в одну смугу
    property real span: Math.abs(Sh.dashSpan)
    readonly property bool spanR: Sh.dashSpan < 0
    Behavior on span { NumberAnimation { duration: 420; easing.type: Easing.OutQuint } }
    function veil(g) { if (span < 1 || !scr) return g.cuts; return g.cuts.concat([spanR ? [scr.width - span - g.x, scr.width] : [-60, span - g.x]]) }

    // ── список вікон: напряму із сокета Hyprland, без запуску процесів ──
    property string buf: ""
    Socket {
        id: sock
        path: Hyprland.requestSocketPath
        onConnectedChanged: if (connected) { sc.buf = ""; write("j/clients"); flush() }
        parser: SplitParser { splitMarker: ""; onRead: d => { sc.buf += d; let l; try { l = JSON.parse(sc.buf) } catch (e) { return } sock.connected = false; sc.place(l) } }
    }
    function ask() { sock.connected = false; sock.connected = true }
    function place(all) {
        const m = mon; if (!m || !m.activeWorkspace) return
        const spec = m.lastIpcObject && m.lastIpcObject.specialWorkspace ? m.lastIpcObject.specialWorkspace.id : 0
        const l = all.filter(c => c.mapped && !c.hidden && c.monitor === m.id && (c.workspace.id === m.activeWorkspace.id || c.pinned))
        game = l.some(c => c.fullscreen >= 2)       // 1 — лише розгорнуте (єдине на столі)
        for (const a in store) if (!all.some(c => c.address === a)) delete store[a]
        const out = {}; let fl = false
        if (!game && !spec) for (let i = 0; i < l.length; i++) {
            const c = l[i], x = c.at[0] - m.x, y = c.at[1] - m.y, w = c.size[0]
            if (c.floating) fl = true
            if (w < 160 || c.size[1] < 60) continue
            let gap = y - S.barH; const cuts = []
            for (let k = 0; k < l.length; k++) if (k !== i) {
                const o = l[k], ox = o.at[0] - m.x, oy = o.at[1] - m.y, ow = o.size[0], oh = o.size[1]
                if (ox >= x + w || ox + ow <= x) continue
                if (!c.floating && !o.floating && oy + oh <= y + 2) gap = Math.min(gap, y - oy - oh)         // вікно згори: сніг лише в проміжку
                if ((o.floating && !c.floating) || (o.floating === c.floating && k > i)) if (oy < y + 10 && oy + oh > y - maxH) cuts.push([ox - x, ox + ow - x])       // накрите іншим вікном
            }
            const mx = Math.min(maxH, Math.max(0, gap + 3))
            if (mx < 4) continue
            out[c.address] = { x: x, y: y, w: w, max: mx, cuts: cuts }
        }
        floating = fl
        const s = JSON.stringify(out)
        if (s !== last) {
            const nids = Object.keys(out), moved = last !== "" && nids.some(a => caps[a] && (caps[a].x !== out[a].x || caps[a].y !== out[a].y || caps[a].w !== out[a].w))
            last = s; caps = out
            if (nids.join() !== ids.join()) ids = nids
            if (moved) { busyMove = true; calm.restart(); return }
        }
        if (busyMove && !calm.running) calm.restart()
    }
    property string last: ""
    property var store: ({})                // сніг вікон, яких зараз не видно (інший стіл, гра) — не починати з нуля
    function hop() { busyMove = true; calm.stop(); deb.restart() }
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (!sc.onWins) return
            if (/^(workspacev2|activespecialv2|openwindow|closewindow|movewindowv2|changefloatingmode|fullscreen|focusedmonv2|configreloaded)$/.test(ev.name)) sc.hop()
        }
    }
    Timer { id: deb; interval: 420; onTriggered: { Hyprland.refreshMonitors(); Qt.callLater(sc.ask) } }        // коли вікна доїхали
    Timer { id: calm; interval: 160; onTriggered: sc.busyMove = false }
    // перетягування мишкою подій не дає: плаваючі вікна перевіряємо частіше, решту — зрідка
    Timer { interval: sc.floating ? 300 : 2500; repeat: true; running: sc.onWins && !deb.running; triggeredOnStart: true; onTriggered: sc.ask() }

    signal fill(real k)
    IpcHandler { target: "snow"; function fill(): void { sc.fill(1) } function clear(): void { sc.fill(0) } }       // насипати одразу / прибрати все
    component SegR: Region {                // одна з 12 ділянок снігу, що ловить мишу
        property var sn
        property int i: 0
        readonly property real t: sc.scoop && sn && sn.opacity > 0.5 ? sn.segs[i] || 0 : 0
        x: sn ? Math.floor(i * sn.width / 12) : 0; width: t > 0 ? Math.ceil(sn.width / 12) : 0
        y: sn ? sn.lineY - t - 3 : 0; height: t > 0 ? t + (sn.drift ? 3 : 4) : 0
    }
    component Strip: PanelWindow {
        id: st
        property alias snow: sn
        screen: sc.scr
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "snow"
        mask: Region {
            SegR { sn: st.snow; i: 0 } SegR { sn: st.snow; i: 1 } SegR { sn: st.snow; i: 2 } SegR { sn: st.snow; i: 3 } SegR { sn: st.snow; i: 4 } SegR { sn: st.snow; i: 5 }
            SegR { sn: st.snow; i: 6 } SegR { sn: st.snow; i: 7 } SegR { sn: st.snow; i: 8 } SegR { sn: st.snow; i: 9 } SegR { sn: st.snow; i: 10 } SegR { sn: st.snow; i: 11 }
        }
        Connections { target: sc; function onFill(k) { sn.fill(k) } }
        Snow {
            id: sn
            width: parent.width; minutes: sc.minutes; scoop: sc.scoop; shade: Qt.tint("#b4c8ea", S.a(S.accent, 0.12))
            HoverHandler { onPointChanged: if (hovered) sn.touch(point.position.x, point.position.y); onHoveredChanged: if (!hovered) sn.leave() }
        }
    }
    Variants {
        model: sc.onWins && !sc.game && Sh.screens.length > 0 ? sc.ids : []
        Strip {
            id: cap
            required property string modelData
            property var g: ({ x: 0, y: 0, w: 200, max: 8, cuts: [] })
            readonly property var now: sc.caps[modelData]
            // нове місце займає, лише коли сніг уже невидимий
            function take() { if (now) { if (g.w > 200 && (g.x !== now.x || g.y !== now.y)) snow.shake(); g = now } }
            onNowChanged: if (snow.opacity < 0.05 || (now && now.x === g.x && now.y === g.y && now.w === g.w)) take()
            Connections { target: cap.snow; function onOpacityChanged() { if (cap.snow.opacity < 0.05) cap.take() } }
            Component.onCompleted: { if (sc.store[modelData]) snow.saved = sc.store[modelData]; take() }
            Component.onDestruction: sc.store[modelData] = snow.state()
            anchors { top: true; left: true }
            margins { left: g.x; top: g.y - snow.line }
            implicitWidth: g.w; implicitHeight: snow.height
            WlrLayershell.layer: WlrLayer.Top
            snow { max: g.max; start: sc.boot ? 0.6 : 0; cuts: sc.veil(g); radius: 18; active: !sc.busyMove; seed: { let h = 7; for (const ch of modelData) h = (h * 31 + ch.charCodeAt(0)) % 99991; return h + 3 } }
        }
    }
    Variants {
        model: tc.winter && !sc.eco && (tc.winterFloor || Quickshell.env("NSHELL_SNOWTEST") === "1") && !sc.game ? Sh.screens : []
        Strip {
            required property var modelData
            screen: modelData
            anchors { left: true; right: true; bottom: true }
            implicitHeight: snow.line
            WlrLayershell.layer: WlrLayer.Bottom
            snow { drift: true; max: sc.floorH; seed: 5; start: 0.25 }
        }
    }
}
