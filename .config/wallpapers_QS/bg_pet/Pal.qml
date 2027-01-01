import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import QtQuick

// Вікно, у якому живе пет: рух, вікна-полиці, миша, музика, таймери. (px, py) — точка під ногами.
PanelWindow {
    id: w
    property var conf: ({})
    property bool present: true
    property var skin: null                                 // Мамбо: cast/mambo/skin.json (+ dir)
    property var sound: null                                // голос: { dir, takes } або null — мовчить
    property color accent: "#ffffff"                        // колір теми: сердечка, зірочки, сяйво
    property real glow: 0                                   // 0 — без сяйва (Небо), 1 — неон
    property real shade: 1                                  // яскравість фігурки під тему
    property real tint: 0                                   // відтінок кольору теми
    readonly property var doll: figure
    function of(group, key, def) { const g = group ? conf[group] : conf; const v = g ? g[key] : undefined; return v === undefined ? def : v }
    function rnd(a, b) { return a + Math.random() * (b - a) }

    readonly property string title: skin && skin.name ? (skin.names || {})[Tr.lang] || skin.name : of("", "name", "")

    visible: present && !!skin; color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "voltix-pal"
    WlrLayershell.layer: of("", "aboveFullscreen", true) ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.keyboardFocus: chat.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    anchors { left: true; right: true; top: true; bottom: true }
    mask: Region {
        Region { item: held ? everything : grip }
        Region { item: menu.open ? menu : null }
        Region { item: chat.open ? chat : null }
    }
    Item { id: everything; anchors.fill: parent }
    HyprlandFocusGrab { windows: [w]; active: menu.open || chat.open; onCleared: { menu.open = false; chat.open = false } }

    readonly property real tallness: Math.max(80, of("", "height", 200))
    readonly property real half: tallness * 0.24            // пів ширини тіла для зіткнень
    property real px: width * 0.7
    property real py: -20
    property real vx: 0
    property real vy: 0
    property real spin: 0
    property real vspin: 0
    property int side: 1                                    // 1 — дивиться вправо
    property string doing: ""                               // walk · flit · dance · sleep · joy · wave · dizzy · talk · ""
    property real until: 0
    property real clock: 0
    property var goal: null                                 // куди йде чи летить: {x, y}
    property var shelf: null                                // вікно, на якому стоїть
    property bool grounded: false
    property bool held: false
    property bool bonked: false                             // вдарилась об край — приземлиться запамороченою
    property var after: null                                // що робити, коли скінчиться поточна дія
    property real lastPat: -9
    property var trail: []
    property real nextRoam: 4
    property real nextWord: 40
    property real calm: 0
    readonly property var player: Mpris.players.values.find(p => p.playbackState === MprisPlaybackState.Playing) || null
    readonly property bool grooving: !!player && of("music", "dance", true)

    onWidthChanged: if (clock < 1 && width > 200) px = width * rnd(0.55, 0.85)      // розмір вікна стає відомим уже після запуску

    // ── вікна як полиці ──
    property var shelves: []
    function look() {
        const ws = Hyprland.focusedWorkspace, m = Hyprland.focusedMonitor
        if (!ws || !m) { shelves = []; return }
        const l = []
        for (const t of Hyprland.toplevels.values) {
            const o = t.lastIpcObject
            if (!o || !o.at || !o.workspace || o.workspace.id !== ws.id || o.hidden || o.fullscreen) continue
            l.push({ id: o.address, x: o.at[0] - m.x, y: o.at[1] - m.y, w: o.size[0], order: o.focusHistoryID })
        }
        shelves = l.filter(a => a.y > tallness * 0.75 && a.w > half * 3)
        if (!shelf) return
        const s = shelves.find(a => a.id === shelf.id)
        if (!s) { shelf = null; grounded = false } else { if (grounded) { px += s.x - shelf.x; py = s.y } shelf = s }
    }
    Timer { running: w.present && w.of("windows", "climb", true); interval: w.shelf ? 350 : 900; repeat: true; triggeredOnStart: true; onTriggered: { Hyprland.refreshToplevels(); soon.restart() } }
    Timer { id: soon; interval: 60; onTriggered: w.look() }
    function landing(from, to) {                            // найвища полиця між старою і новою висотою
        let best = null
        for (const s of shelves) if (from <= s.y + 2 && to >= s.y && px > s.x && px < s.x + s.w && (!best || s.y < best.y)) best = s
        return best
    }

    // ── робочі столи ──
    property int desk: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    property int cameFrom: desk
    property bool carried: false
    onDeskChanged: {
        const d = desk > cameFrom ? 1 : -1; cameFrom = desk
        shelf = null; grounded = false; look()
        if (!present || held || !of("desks", "follow", true)) return
        if (carried) { carried = false; return }
        if (doing === "sleep") return
        px = d > 0 ? -half * 2 : width + half * 2; py = height; vx = vy = spin = vspin = 0
        goal = { x: d > 0 ? width * rnd(0.12, 0.45) : width * rnd(0.55, 0.88), quick: true }; start("walk", 30)
    }

    // ── що вона робить ──
    function start(what, sec, then) { if (what !== "walk" && what !== "flit") goal = null; doing = what; until = clock + (sec || 1e9); calm = 0; after = then || null }
    function rest() { doing = ""; goal = null; after = null; nextRoam = clock + rnd(...of("roam", "every", [3, 16])) }
    function finish() { const f = after; after = null; if (f) f(); else rest() }
    function wakeUp() { if (doing === "sleep") rest() }
    function deed(cmd) {
        const [what, ...more] = String(cmd).trim().split(/\s+/), arg = more.join(" ")
        if (what === "toggle") return deed(present ? "hide" : "show")
        if (what === "hide") { menu.open = chat.open = false; present = false; return }
        if (what === "quit") return Qt.quit()
        if (!present) { present = true; px = width * rnd(0.3, 0.7); py = -10; vx = vy = 0; grounded = false; start("", 0); voice.play("hello") }
        else if (what === "show") { wakeUp(); start("wave", 1.8); voice.play("hello") }
        if (what === "menu") menu.open = !menu.open
        else if (what === "chat") { wakeUp(); chat.open = !chat.open }
        else if (what === "pet") pat()
        else if (what === "dance") start("dance", 9)
        else if (what === "wave") { start("wave", 1.8); voice.play("hello") }
        else if (what === "sleep") { if (doing === "sleep" || doing === "yawn") return; voice.play("yawn"); start("yawn", 2.4, () => start("sleep")); note("You fell asleep.") }
        else if (what === "wake") wakeUp()
        else if (what === "hop") hop(430)
        else if (what === "flip") { hop(620); vspin = 540 * side }
        else if (what === "fly") flit()
        else if (what === "travel") travel(arg === "left" ? -1 : arg === "right" ? 1 : Math.random() < 0.5 ? -1 : 1)
        else if (what === "cheer") cheer()
        else if (what === "sit") start("sit", rnd(10, 22))
        else if (what === "look") start("look", 3.4)
        else if (what === "trip") trip()
        else if (what === "bonk" || what === "burst") { if (grounded) { start("bonk", 0.9, () => dizzy()); voice.play("bump"); knock(900) } }
        else if (what === "timer") clockwork.start(Number(arg) || 25)
        else if (what === "stopwatch") clockwork.stopwatch()
        else if (what === "stop") clockwork.stop()
        else if (what === "forget") { mind.forget(); say(Tr.t("Усе, почнемо з чистого аркуша")) }
    }
    function hop(v) { if (!grounded) return; vy = -v; grounded = false; shelf = null }
    function flit(to) {                                     // перелетіти: на вікно або просто деінде
        const s = shelves.length && Math.random() < 0.75 ? shelves[Math.floor(Math.random() * shelves.length)] : null
        const x = to !== undefined ? to : s ? rnd(s.x + half, s.x + s.w - half) : rnd(half * 2, width - half * 2)
        goal = { x: Math.max(half, Math.min(width - half, x)), y: s ? s.y - 26 : height - rnd(60, 260), x0: px, y0: py, arc: rnd(50, 130) }
        const d = Math.hypot(goal.x - px, goal.y - py); goal.time = Math.max(1.1, d / 330); goal.t = 0
        goal.arc = Math.min(goal.arc, Math.max(0, Math.min(py, goal.y) - tallness)); grounded = false; shelf = null; vx = vy = 0
        start("flit", goal.time + 1); voice.play("flutter", 0.7)
    }
    function travel(d) {
        if (d < 0 && desk <= 1) d = 1                        // лівіше першого столу нічого немає
        carried = true; goal = { x: d > 0 ? width + half * 3 : -half * 3, quick: true, then: () => { shift(d); px = d > 0 ? -half * 2 : width + half * 2; goal = { x: d > 0 ? width * 0.25 : width * 0.75, quick: true } } }
        start("walk", 40); note("You ran to another workspace.")
    }
    function shift(d) { carried = true; Hyprland.dispatch('hl.dsp.focus({ workspace = "' + (d > 0 ? "+1" : "-1") + '" })'); uncarry.restart() }
    Timer { id: uncarry; interval: 700; onTriggered: w.carried = false }
    function pat() {                                        // погладили: мружиться, сердечка; повтор лише продовжує
        wakeUp(); const again = doing === "pat"
        if (doing !== "pat" && doing && !["", "sit", "look", "walk", "joy", "wave", "talk"].includes(doing)) return
        start("pat", 2.4); sparks.burst(again ? 3 : 8, "heart")
        if (clock - lastPat > 2) { voice.play("giggle"); note("The user petted you.") }
        lastPat = clock
    }
    function cheer() { wakeUp(); start("cheer", 1.5, () => start("cheer", 1.5)); voice.play("cheer"); sparks.burst(5, "star") }
    function dizzy() { start("dizzy", 2.6); sparks.orbit(4, 2.6) }
    function trip() { if (!grounded) return; vx = 0; goal = null; voice.play("oops"); start("trip", 1.6, () => start("sit", 1.4)); note("You tripped and fell, then got back up.") }
    function bonk(sp) {                                     // вдарилась об край: відскакує, «ой», а внизу — зірочки
        bonked = true; start("bonk", 0.9); voice.play("bump", Math.min(1.3, sp / 1800)); knock(sp)
        note("You were thrown hard and bonked into the edge of the screen.")
    }

    // ── рух ──
    function step(dt) {
        clock += dt; calm += dt
        if (until && clock > until && doing) finish()
        const ground = shelf ? shelf.y : height
        let ax = 0
        if (held) {
            const tx = mouse.at.x - mouse.grab.x, ty = mouse.at.y - mouse.grab.y, ox = px
            px += (tx - px) * (1 - Math.exp(-dt * 34)); py += (ty - py) * (1 - Math.exp(-dt * 34))
            ax = (px - ox) / dt; doll.swing += (Math.max(-1, Math.min(1, ax / 1300)) - doll.swing) * (1 - Math.exp(-dt * 12))
            spin += (doll.swing * 26 - spin) * (1 - Math.exp(-dt * 10))
            return
        }
        doll.swing *= Math.exp(-dt * 6)
        if (doing === "flit" && goal) {
            goal.t += dt; const u = Math.min(1, goal.t / goal.time), e = u * u * (3 - 2 * u), nx = goal.x0 + (goal.x - goal.x0) * e
            if (Math.abs(nx - px) > 0.2) side = nx > px ? 1 : -1
            px = nx; py = goal.y0 + (goal.y - goal.y0) * e - Math.sin(u * Math.PI) * goal.arc
            if (u >= 1) { rest(); vx = 0; vy = 40 }
            return
        }
        if (!grounded) {
            const fall = py
            vy += of("motion", "gravity", 1500) * dt; const drag = Math.exp(-dt * 0.55); vx *= drag; vspin *= Math.exp(-dt * 0.7)
            px += vx * dt; py += vy * dt; spin += vspin * dt
            const sp = Math.hypot(vx, vy), b = of("motion", "bounce", 0.32), hit = px < half ? -1 : px > width - half ? 1 : 0
            if (hit && !(goal && goal.quick)) {
                if (Math.abs(vx) > of("desks", "throwSpeed", 1900) && Hyprland.focusedWorkspace && (hit > 0 || Hyprland.focusedWorkspace.id > 1)) { shift(hit); px = hit > 0 ? half : width - half; note("The user threw you to another workspace."); return }
                px = hit < 0 ? half : width - half; vx *= -0.5; vspin = -vspin * 0.6 + vy * 0.2 * hit
                if (sp > of("motion", "bonkSpeed", 1500)) bonk(sp); else knock(sp)
            }
            if (py < tallness * 0.9 && vy < 0 && fall > tallness * 0.5) { py = tallness * 0.9; vy *= -0.45; if (sp > of("motion", "bonkSpeed", 1500)) bonk(sp); else knock(sp) }
            const s = vy > 0 ? landing(fall, py) : null, y = s ? s.y : height
            if (vy > 0 && py >= y) {
                py = y
                if (vy > 260) { doll.now.tall = 1 - Math.min(0.24, vy / 6000); doll.now.wide = 1 + Math.min(0.2, vy / 7000); voice.play("land", Math.min(1.2, vy / 900)); knock(vy) }
                if (vy * b > 120) { vy *= -b; vspin = vx * 0.5; vx *= 0.75 }
                else { const daze = bonked || Math.abs(vspin) > 420 || sp > 1500; vy = 0; vspin = 0; grounded = true; shelf = s; bonked = false; if (daze) dizzy(); else if (doing === "bonk") rest() }
            }
            return
        }
        spin = ((spin + 180) % 360 + 360) % 360 - 180; spin *= Math.exp(-dt * 14); if (Math.abs(spin) < 0.2) spin = 0
        if (doing === "walk" && goal) {
            const d = goal.x - px, v = of("roam", "speed", 130) * (goal.quick ? 2 : 1)
            if (Math.abs(d) < 4) { px = goal.x; vx = 0; if (goal.then) { const f = goal.then; goal = null; f() } else rest() }
            else { side = d > 0 ? 1 : -1; vx += (side * v - vx) * (1 - Math.exp(-dt * 9)) }
        } else vx *= Math.exp(-dt * 5)
        px += vx * dt
        if (!goal || !goal.quick) { if (px < half) { px = half; vx = 0 } if (px > width - half) { px = width - half; vx = 0 } }
        if (shelf && (px < shelf.x || px > shelf.x + shelf.w)) { shelf = null; grounded = false; vy = 0 } else if (py !== ground) py = ground
    }
    function knock(v) { doll.kick(Math.min(320, v * 0.2)) }
    function think() {                                      // раз на пів секунди: чим зайнятись
        if (held || !grounded || menu.open || chat.open || mind.busy) return
        if (clock > nextWord) { const c = of("", "chatter", [30, 150]); nextWord = clock + rnd(c[0], c[1]); if (doing !== "sleep" && c[0] < 1e5) { voice.play(Math.random() < 0.8 ? "hum" : "giggle"); doll.gasp(0.5) } }
        if (doing === "walk" && !goal?.quick && Math.random() < 0.006 * of("roam", "clumsy", 1)) return trip()
        if (doing) return
        const nap = of("", "napAfter", 0); if (nap > 0 && calm > nap) return deed("sleep")
        doll.gaze = Math.random() < 0.25 ? rnd(-1, 1) : doll.gaze; if (Math.random() < 0.1) doll.gaze = 0
        if (!of("roam", "on", true) || clock < nextRoam) return
        if (grooving && Math.random() < 0.7) { nextRoam = clock + rnd(6, 14); return }
        const r = Math.random(), fly = of("roam", "fly", 0.3)
        if (r < fly) return flit()
        if (r > 0.97) return cheer()
        if (r > 0.93) return start("wave", 1.6)
        if (r > 0.86) return start("look", 3.4)
        if (r > 0.78 && calm > 8) return start("sit", rnd(8, 20))
        if (r > 0.75 && calm > 20) { voice.play("yawn", 0.7); return start("yawn", 2.4) }
        let to = px + (Math.random() < 0.5 ? -1 : 1) * rnd(90, 520)
        if (shelf && Math.random() > of("windows", "stepOff", 0.25)) to = Math.max(shelf.x + half, Math.min(shelf.x + shelf.w - half, to))
        goal = { x: Math.max(half, Math.min(width - half, to)) }; start("walk", 20)
        if (Math.random() < of("roam", "hop", 0.2)) hop(360)
    }
    Timer { running: w.present; interval: 500; repeat: true; onTriggered: w.think() }

    // У спокої — 30 кадрів на секунду, у русі — частота екрана
    readonly property bool lively: held || !grounded || Math.abs(vx) > 1 || spin !== 0 || sparks.busy || ["walk", "flit", "joy", "dizzy", "dance", "pat", "cheer", "bonk", "trip", "run", "look", "yawn", "wave"].includes(doing) || grooving && doing === ""
    readonly property string mood: held ? "held" : doing === "flit" ? "flit" : doing === "bonk" ? "bonk" : !grounded && (Math.abs(vspin) > 60 || vy > 420 || vy < -450) ? "air" : mind.speaking ? "talk" : doing === "walk" && goal && goal.quick ? "run" : doing || (grooving ? "dance" : "idle")
    function frame(dt) { step(dt); doll.speed = Math.abs(vx); doll.tick(dt); if (sparks.busy) sparks.step(dt) }
    FrameAnimation { running: w.present && w.lively; onTriggered: w.frame(Math.min(0.034, frameTime)) }
    Timer { running: w.present && !w.lively; interval: w.doing === "sleep" ? 66 : 33; repeat: true; onTriggered: w.frame(interval / 1000) }

    // ── музика ──
    readonly property string song: grooving && player.trackTitle ? player.trackTitle : ""
    onSongChanged: if (song.length && present && of("music", "titles", true)) naming.restart()
    Timer { id: naming; interval: 1200; onTriggered: if (w.song.length && w.doing !== "sleep" && !mind.busy) { w.say("♪ " + w.song + (w.player.trackArtist ? " — " + w.player.trackArtist : ""), 5000); w.note("Music now playing: " + w.song) } }
    Timer { running: w.present && w.mood === "dance"; interval: w.of("music", "beat", 520) * 2; repeat: true; onTriggered: sparks.burst(1, "note") }
    Timer { running: w.present && w.doing === "sleep"; interval: 1900; repeat: true; onTriggered: sparks.burst(1, "z") }

    // ── вигляд ──
    Sparks { id: sparks; anchors.fill: parent; from: Qt.point(w.px, w.py - w.tallness * 0.6); head: Qt.point(w.px, w.py - w.tallness * 0.99); size: w.tallness; accent: w.accent }
    Rectangle {                                             // тінь під ногами
        readonly property real up: Math.max(0, (w.shelf ? w.shelf.y : w.height) - w.py)
        visible: w.grounded && w.doing !== "trip"; x: w.px - width / 2; y: w.py - height / 2 - 1; width: w.tallness * 0.36; height: w.tallness * 0.035; radius: height / 2; color: "#000000"; opacity: 0.3
    }
    Item {
        id: body
        width: w.tallness * 0.8; height: w.tallness; x: w.px - width / 2; y: w.py - height * 0.976
        transform: [Scale { origin.x: body.width / 2; xScale: w.side }, Rotation { origin.x: body.width / 2; origin.y: body.height * 0.6; angle: w.spin }]
        Figure { id: figure; height: w.tallness; skin: w.skin || ({}); mood: w.mood; beat: w.of("music", "beat", 520); accent: w.accent; glow: w.glow; shade: w.shade; tint: w.tint }
    }
    Item { id: grip; x: w.px - width / 2; y: w.py - height; width: w.tallness * 0.52; height: w.tallness * 0.86 }
    MouseArea {
        id: mouse
        property point at: Qt.point(0, 0)
        property point grab: Qt.point(0, 0)
        property point down: Qt.point(0, 0)
        x: w.held ? 0 : grip.x; y: w.held ? 0 : grip.y; width: w.held ? w.width : grip.width; height: w.held ? w.height : grip.height
        hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: w.held ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        // гладити — водити туди-сюди по голові (з кнопкою чи без); тягнути вгору-вниз або за тіло — підняти
        property real rubX: 0
        property int rubDir: 0
        property int rubs: 0
        property real rubT: 0
        property bool stroke: false
        function sample(e) { at = Qt.point(e.x + x, e.y + y); w.trail.push({ x: at.x, y: at.y, t: Date.now() }); while (w.trail.length > 24) w.trail.shift() }
        function onHead(e) { return e.y < height * 0.42 }
        function rub(e, need) {                              // рахує розвороти руки над головою
            const t = Date.now(); if (t - rubT > 700) { rubs = 0; rubDir = 0; rubX = e.x }
            rubT = t; const d = e.x - rubX
            if (Math.abs(d) < width * 0.12) return false
            const dir = d > 0 ? 1 : -1; rubX = e.x
            if (dir !== rubDir) { rubDir = dir; rubs++ }
            if (rubs >= need) { rubs = 1; w.pat(); return true }
            return false
        }
        onPressed: e => {
            if (e.button === Qt.RightButton) { menu.open = !menu.open; return }
            menu.open = false; w.trail = []; sample(e); down = at; grab = Qt.point(at.x - w.px, at.y - w.py)
            stroke = onHead(e) && w.grounded; rubs = 0; rubDir = 0; rubX = e.x; rubT = Date.now()
        }
        onPositionChanged: e => {
            if (!(pressedButtons & Qt.LeftButton)) {
                doll.gaze = Math.max(-1, Math.min(1, (e.x - width / 2) / width * 2)) * w.side
                if (onHead(e) && w.grounded && !chat.open) rub(e, 4)
                return
            }
            sample(e)
            const dx = at.x - down.x, dy = at.y - down.y
            if (stroke && !w.held) {                         // по голові вбік — гладить; помітно вгору-вниз — бере в руки
                if (Math.abs(dy) < w.tallness * 0.14 && Math.abs(dx) < width * 1.4) { rub(e, 3); return }
                stroke = false
            }
            if (!w.held && Math.hypot(dx, dy) > 7) { w.wakeUp(); w.held = true; w.grounded = false; w.shelf = null; w.goal = null; w.doing = ""; w.after = null; w.vspin = 0; voice.play("pick"); w.note("The user picked you up.") }
        }
        onReleased: e => {
            if (e.button !== Qt.LeftButton) return
            if (!w.held) { if (!chat.open && w.doing !== "pat") w.pat(); return }
            w.held = false; const t = Date.now(), l = w.trail.filter(s => t - s.t < 90)
            let vx = 0, vy = 0
            if (l.length > 1) { const a = l[0], b = l[l.length - 1], s = Math.max(0.012, (b.t - a.t) / 1000), k = w.of("motion", "throwPower", 0.8); vx = (b.x - a.x) / s * k; vy = (b.y - a.y) / s * k }
            const sp = Math.hypot(vx, vy), top = w.of("motion", "topSpeed", 2600); if (sp > top) { vx *= top / sp; vy *= top / sp }
            w.vx = vx; w.vy = vy; w.vspin = sp > 300 ? vx * 0.45 : 0
            if (sp > 300) { w.side = vx > 0 ? 1 : -1; voice.play("whee"); w.note("The user threw you.") } else voice.play("drop")
        }
        onExited: doll.gaze = 0
    }

    // ── слова, меню, розмова ──
    function say(text, ms) { words.show(String(text), ms || Math.max(2600, String(text).length * 75)) }
    function ask(text) { chat.open = false; wakeUp(); mind.ask(text) }
    function note(text) { mind.note(text) }
    readonly property rect about: Qt.rect(px - tallness * 0.3, py - tallness, tallness * 0.6, tallness)
    Words { id: words; near: w.about; room: Qt.size(w.width, w.height) }
    Clockwork { id: clockwork; near: w.about; raised: words.shown ? words.height + 6 : 0; room: Qt.size(w.width, w.height); onDone: { w.cheer(); voice.play("timer", 1.6); w.say(Tr.t("Час вийшов!"), 9000); Quickshell.execDetached(["notify-send", "-a", "Voltix", w.title, Tr.t("Час вийшов!")]) } }
    Menu { id: menu; items: w.of("", "menu", []); near: w.about; room: Qt.size(w.width, w.height); onPicked: it => { if (it.run) Quickshell.execDetached(["sh", "-c", it.run]); else w.deed(it.do) } }
    Chat { id: chat; near: w.about; room: Qt.size(w.width, w.height); name: w.title; onSent: t => w.ask(t); onOpenChanged: if (open) { voice.play("ask"); doll.gaze = 0 } }
    Mind {
        id: mind; conf: w.conf
        onWords: (t, end) => w.say(t, end ? 0 : 120000)
        onDeed: d => w.deed(d)
        onStarted: w.say("…", 120000)
    }
    Voice { id: voice; volume: w.of("", "volume", 0.4); sound: w.sound }
}
