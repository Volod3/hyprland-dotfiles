import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Shapes

// ═══════════════════════════════════════════════════════════════════
//  Тема «Drunken Goddess Reflux»: барна стійка Пандемоніуму на столі.
//  За правилами гри: три однакові чарки, міцність (ABV) прихована. Ти п'єш, потім Femme. У кого сп'яніння дійде до межі — той програв раунд.
//  Монети — на «Deceptions»: Check — підгледіти одну чарку, Change — налити нові.
//  Вкладки під стійкою — решта бару: келих (заряд), карта Femme, монета «подвоїти чи програти», пляшки (музика й інструмент), останнє замовлення (таймер).
//  Сцени малює shared/bar.frag, карту — shared/holo.frag. Портрет і монета — з офіційних матеріалів гри (tools/themes/gen_reflux.py), у репозиторії їх немає.
// ═══════════════════════════════════════════════════════════════════
Gizmo {
    id: rx
    key: "reflux"; shader: Qt.resolvedUrl("bar.frag.qsb"); w: 372; h: 356; foot: 52; hot: [2, 88, 368, 266]; clickAct: true; caption: false; free: toy === "game"
    toys: [ { id: "game", n: "Чарки", h: "у кого сп'яніння дійде до 21 — програв" }, { id: "glass", n: "Келих", h: "заряд батареї · потягни — розхлюпається" }, { id: "card", n: "Карта", h: "клік — перевернути" },
            { id: "coin", n: "Монета", h: "клік — ставка 5: рогата подвоює" }, { id: "music", n: "Пляшки", h: "грають разом з музикою · клік — нота" }, { id: "timer", n: "Таймер", h: "коліщатко — хвилини, клік — старт" } ]
    tex: coinTex
    Image { id: coinTex; source: rx.art + "coin.png"; visible: false; mipmap: true }
    readonly property string art: "file://" + S.qs + "/bg_parallax_MDRG/assets/parallax_backgrounds/reflux/"
    readonly property int limit: 21
    property int fem: 0
    property int you: 0
    property int round: 1
    property int turn: 1
    property int coins: 12
    property int wins: 0
    property var abv: [3, 5, 8]
    property var gone: ["", "", ""]           // "" | you | fem | left
    property var seen: [false, false, false]
    property string phase: "you"              // you | wait | over
    property string line: ""
    FileView { id: mem; path: S.home + "/.cache/nshell-reflux.json"; blockLoading: true; printErrors: false }
    Component.onCompleted: { try { const m = JSON.parse(mem.text()); coins = m.coins; wins = m.wins } catch (e) {} pour() }
    function save() { mem.setText(JSON.stringify({ coins: coins, wins: wins })) }
    function pour() { const a = []; while (a.length < 3) { const v = 1 + Math.floor(Math.random() * 9); if (!a.includes(v)) a.push(v) } abv = a; gone = ["", "", ""]; seen = [false, false, false]; phase = "you" }
    function put(l, i, v) { const c = l.slice(); c[i] = v; return c }
    function drink(i) {
        if (phase === "over") { again(); return }
        if (phase !== "you" || gone[i]) return
        gone = put(gone, i, "you"); you += abv[i]; phase = "wait"; Sh.tool(["sfx", "drink:toy"])
        if (you >= limit) finish(false); else femT.start()
    }
    // Femme теж не знає міцності — але іноді «відчуває» найслабшу
    Timer { id: femT; interval: 1100; onTriggered: {
        const l = [0, 1, 2].filter(i => !rx.gone[i]); l.sort((a, b) => rx.abv[a] - rx.abv[b]); const i = Math.random() < 0.42 ? l[0] : l[Math.floor(Math.random() * l.length)]
        rx.gone = rx.put(rx.gone, i, "fem"); rx.fem += rx.abv[i]; Sh.tool(["sfx", Math.random() < 0.4 ? "femme:toy" : "drink:toy"])
        if (rx.fem >= rx.limit) rx.finish(true); else nextT.start() } }
    Timer { id: nextT; interval: 1500; onTriggered: { rx.turn++; rx.coins++; rx.save(); rx.pour(); Sh.tool(["sfx", "pour:toy"]) } }
    function finish(win) {
        phase = "over"
        if (win) { coins += 16; wins++; Sh.tool(["sfx", "win:toy2"]); say("No one's ever done this to me before... Ahh, you're incredible, darling.") }
        else { Sh.tool(["sfx", "lose:error"]); say("Surrender your life to me, darling. Let's spend eternity together.") }
        save()
    }
    // ── решта бару ──
    property int side: 0                        // монета: 0 — рогата, 1 — хрест
    property int next: 0
    property int hitN: -1
    property int bet: 0
    property string res: ""
    extra: Qt.vector4d(side, next, hitN, 0)
    actMs: toy === "coin" ? 1500 : toy === "music" ? 900 : 1300
    onActed: id => {
        if (id === "glass") { shake(0.6); flash(); Sh.tool(["sfx", "slosh:toy"]) }
        else if (id === "coin") { if (coinT.running) return; side = next; next = Math.random() < 0.5 ? 0 : 1; bet = Math.min(5, coins); res = ""; flash(); coinT.start(); Sh.tool(["sfx", "flip:toy"]) }
        else if (id === "music") strike()
        else if (id === "card") { back = !back; if (back) fate = fates[Math.floor(Math.random() * fates.length)]; Sh.tool(["sfx", back ? "card:toy2" : "tab:toy2"]) }
    }
    function strike() { const n = Math.floor((rawX - 10) / 44); if (n < 0 || n > 7) return; hitN = n; flash(); Sh.tool(["sfx", "volume", 25 + n * 10]) }
    Timer { id: coinT; interval: 1330; onTriggered: { const won = rx.next === 0; if (rx.bet) { rx.coins += won ? rx.bet : -rx.bet; rx.save() } rx.res = won ? "+" + (rx.bet || 1) : "−" + rx.bet; if (won && !rx.bet) { rx.coins++; rx.save() } Sh.tool(["sfx", won ? "coin-win:toy2" : "coin-lose:toy"]) } }
    property bool back: false
    property string fate: ""
    readonly property var fates: ["Сьогодні тобі пощастить. Або ні. Наливай.", "Не вір третій чарці. Вона бреше.", "Хтось думає про тебе. Можливо, це я.", "Закрий ще одну вкладку, darling. Стане легше.", "Ризикни. Монета вже на твоєму боці.", "Те, що ти відкладаєш, займе десять хвилин.",
                                "Вода теж напій. Випий склянку.", "Ця ніч довша, ніж здається.", "Збережи файл. Просто повір мені.", "Скажи «так» — і подивимось, що буде."]
    onToyChanged: { res = ""; if (toy !== "card") back = false }
    onEvent: ev => { if (ev !== "toy" && ev !== "toy2" && ev !== "volume" && (toy === "glass" || toy === "timer")) shake(0.5) }
    function again() { round++; turn = 1; you = 0; fem = 0; say(""); pour(); Sh.tool(["sfx", "cheers:toy2"]) }
    function check() { const l = [0, 1, 2].filter(i => !gone[i] && !seen[i]); if (phase !== "you" || coins < 5 || l.length < 2) return; coins -= 5; seen = put(seen, l[Math.floor(Math.random() * l.length)], true); Sh.tool(["sfx", "femme:toy2"]); save() }
    function change() { if (phase !== "you" || coins < 3) return; coins -= 3; pour(); Sh.tool(["sfx", "pour:toy2"]); save() }
    function say(x) { line = x; if (x) lineT.restart() }
    Timer { id: lineT; interval: 9000; onTriggered: rx.line = "" }
    Connections { target: Sh; function onFx(ev) {
        if (ev === "unlock" || ev === "theme") rx.say("Surrender your life to me, darling. Let's spend eternity together.")
        else if (ev === "critical") rx.say("Darling, батарея майже порожня.")
    } }

    component Num: Text { font.family: "Risque"; color: "#fff4f7"; font.pixelSize: 30; horizontalAlignment: Text.AlignHCenter; renderType: Text.QtRendering }
    // мазок пензлем, як написи в грі
    component Brush: Item {
        id: br
        property color ink: S.accent
        property string text: ""
        property color fg: "#1a0610"
        property bool on: true
        property bool plain: false
        signal hit()
        width: 120; height: 30; opacity: on ? 1 : 0.42
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Shape {
            anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1; fillColor: bma.containsMouse && br.on && !br.plain ? Qt.lighter(br.ink, 1.22) : br.ink
                PathPolyline { path: { const w = br.width, h = br.height, l = [[7, 0], [w - 1, 0], [w - 8, .14], [w - 3, .2], [w - 11, .36], [w - 2, .44], [w - 9, .62], [w - 5, .7], [w - 14, .86], [w - 9, 1], [3, 1], [10, .84], [1, .76], [8, .56], [2, .5], [9, .3], [4, .22], [12, .12], [7, 0]]
                                       return l.map(p => Qt.point(p[0], p[1] * h)) } }
            }
        }
        Text { anchors.centerIn: parent; text: br.text; color: br.fg; font.family: S.sans; font.weight: Font.Bold; font.pixelSize: br.width < 70 ? 12 : 13 }
        scale: bma.pressed && !plain ? 0.95 : 1; Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
        MouseArea { id: bma; anchors.fill: parent; enabled: !br.plain; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: br.hit() }
    }
    component Coin: Item {
        width: 26; height: 26
        Rectangle { anchors.fill: parent; radius: width / 2; color: "#c81e1e"; border.width: 1.5; border.color: "#ffffff"; visible: ci.status !== Image.Ready
                    Rectangle { width: 5; height: 6; radius: 2; x: 7; y: 11 } Rectangle { width: 5; height: 6; radius: 2; x: 14; y: 11 } }
        Image { id: ci; anchors.fill: parent; source: rx.art + "coin.png"; sourceSize: Qt.size(64, 64); mipmap: true }
    }
    // чарка з рожевим напоєм
    component Shot: Item {
        id: sh
        property int n: 0
        readonly property string who: rx.gone[n]
        readonly property bool open: who !== "" || rx.seen[n] || rx.phase === "over"
        property real fill: who === "you" || who === "fem" ? 0.05 : 0.70
        Behavior on fill { NumberAnimation { duration: 620; easing.type: Easing.InOutQuad } }
        width: 66; height: 92
        scale: sma.pressed ? 0.95 : 1
        transform: Rotation { origin.x: 33; origin.y: 88; angle: tilt.a }
        NumberAnimation { id: tilt; property real a: 0; target: tilt; property: "a"; from: sh.who === "fem" ? 26 : -26; to: 0; duration: 900; easing.type: Easing.OutElastic }
        onWhoChanged: if (who === "you" || who === "fem") tilt.restart()
        Shape {
            anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
            ShapePath {                             // напій
                strokeWidth: -1
                fillGradient: LinearGradient { y1: 14; y2: 86; GradientStop { position: 0; color: "#ffb3dc" } GradientStop { position: 0.35; color: "#ff4fa0" } GradientStop { position: 1; color: "#8d1d86" } }
                PathPolyline { path: { const y = 80 - 66 * sh.fill, q = (80 - y) / 66 * 6; return [Qt.point(15 - q, y), Qt.point(51 + q, y), Qt.point(51, 80), Qt.point(15, 80), Qt.point(15 - q, y)] } }
            }
            ShapePath { strokeWidth: 2.2; strokeColor: "#f7dcea"; fillColor: "#18ffffff"; joinStyle: ShapePath.RoundJoin; PathPolyline { path: [Qt.point(8, 12), Qt.point(58, 12), Qt.point(52, 86), Qt.point(14, 86), Qt.point(8, 12)] } }
            ShapePath { strokeWidth: 3; strokeColor: "#90ffffff"; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathPolyline { path: [Qt.point(16, 20), Qt.point(19, 62)] } }
        }
        Num { anchors.horizontalCenter: parent.horizontalCenter; y: 32; text: sh.open ? rx.abv[sh.n] : "?"; font.pixelSize: 34; style: Text.Outline; styleColor: "#b01a0a14"; color: sh.open ? "#d9ff66" : "#ffffff"
              onTextChanged: { scale = 0.3; scale = 1 } Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutBack } } }
        T { anchors.horizontalCenter: parent.horizontalCenter; y: 87; visible: sh.who === "you" || sh.who === "fem"; text: sh.who === "you" ? "YOU" : "FEMME"; font.pixelSize: 10; font.weight: Font.Bold; color: sh.who === "you" ? "#7dff5a" : "#d07bff" }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 9; width: 54; height: 4; radius: 2; color: "transparent"; border.width: 2; border.color: S.accent; opacity: sma.containsMouse && rx.phase === "you" && !sh.who ? 0.9 : 0; Behavior on opacity { NumberAnimation { duration: 180 } } }
        MouseArea { id: sma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rx.drink(sh.n) }
    }
    component Gauge: Rectangle {
        property real v: 0
        property color c: "white"
        width: 8; height: 78; radius: 2; color: "#0d060b"; border.width: 1; border.color: "#5b3b45"
        Rectangle { x: 1.5; width: 5; radius: 1.5; anchors.bottom: parent.bottom; anchors.bottomMargin: 1.5; height: (parent.height - 3) * Math.min(1, parent.v); color: parent.c; Behavior on height { NumberAnimation { duration: 700; easing.type: Easing.OutBounce } } }
    }

        // репліка
        Item {
            x: 6; y: 0; width: 360; height: 82; opacity: rx.line ? 1 : 0; visible: opacity > 0; scale: 0.94 + 0.06 * opacity
            Behavior on opacity { NumberAnimation { duration: 320 } }
            property string kept: ""
            Connections { target: rx; function onLineChanged() { if (rx.line) sayT.text = rx.line } }
            Rectangle { x: 34; y: 8; width: 324; height: 66; radius: 5; color: "#ee120a10"; border.width: 1; border.color: "#55ffc4dc" }
            Brush { x: 76; y: -2; width: 128; height: 21; plain: true; text: "Femme Soule"; ink: S.accent }
            RoundImage { x: 0; y: 6; width: 70; height: 70; source: rx.art + "femme.png"; radius: 35 }
            Rectangle { x: 0; y: 6; width: 70; height: 70; radius: 35; color: "transparent"; border.width: 2; border.color: S.accent }
            Text { id: sayT; x: 80; y: 24; width: 270; height: 48; wrapMode: Text.WordWrap; verticalAlignment: Text.AlignVCenter; color: "#fff1f6"; font.family: S.sans; font.pixelSize: 12; font.weight: Font.Medium; elide: Text.ElideRight; maximumLineCount: 3 }
        }
        Page {
            page: "game"
        // темна стійка під усім: на строкатих шпалерах гру добре видно
        Rectangle { x: 2; y: 198; width: 368; height: 158; radius: 14; color: "#c4110a0f"; border.width: 1; border.color: "#40ffb3d6" }
        // дошка рахунку
        Rectangle {
            id: board; x: 92; y: 88; width: 188; height: 104; radius: 5; color: "#f0100b0e"; border.width: 4; border.color: "#3a2027"
            Gauge { x: -16; y: 13; v: rx.fem / rx.limit; c: "#c63bff" }
            Gauge { x: 196; y: 13; v: rx.you / rx.limit; c: "#3bd648" }
            Rectangle { x: 93; y: 12; width: 1.5; height: 80; color: "#8a5561" }
            Repeater { model: 2
                Item { required property int index; x: 4 + index * 90; width: 90; height: 104
                    Num { y: 8; width: 90; text: index ? "YOU" : "FEMME"; font.pixelSize: 17 }
                    Num { id: sc; y: 27; width: 90; text: index ? rx.you : rx.fem; font.pixelSize: 40; color: Number(text) >= rx.limit ? S.accent : "#fff4f7"; onTextChanged: bump.restart()
                          NumberAnimation { id: bump; target: sc; property: "scale"; from: 1.5; to: 1; duration: 420; easing.type: Easing.OutBack } }
                    Rectangle { x: 24; y: 74; width: 42; height: 1.5; color: "#8a5561" }
                    Num { y: 76; width: 90; text: rx.limit; font.pixelSize: 17; color: "#c9a8b4" } } }
        }
        // чарки на стійці
        Rectangle { x: 42; y: 305; width: 288; height: 8; radius: 3; color: "#2a141c"; border.width: 1; border.color: "#6b3a4a" }
        Row { x: 63; y: 218; spacing: 24; Repeater { model: 3; Shot { required property int index; n: index } } }
        Row {
            x: 10; y: 321; spacing: 6
            Brush { width: 92; text: "Check · 5"; ink: "#f6e9ee"; on: rx.phase === "you" && rx.coins >= 5; onHit: rx.check() }
            Brush { width: 98; text: "Change · 3"; ink: "#f6e9ee"; on: rx.phase === "you" && rx.coins >= 3; onHit: rx.change() }
            Brush { width: 92; text: rx.phase === "over" ? "Ще раунд" : "R" + rx.round + " · T" + rx.turn; plain: rx.phase !== "over"; onHit: rx.again() }
            Row { spacing: 5; anchors.verticalCenter: parent.verticalCenter; leftPadding: 2; Coin { anchors.verticalCenter: parent.verticalCenter } Num { anchors.verticalCenter: parent.verticalCenter; text: rx.coins; font.pixelSize: 21; style: Text.Outline; styleColor: "#a0100810" } }
        }
        T { anchors.horizontalCenter: parent.horizontalCenter; y: 201; text: rx.phase === "you" ? "Обери чарку" : rx.phase === "over" ? (rx.fem >= rx.limit ? "Femme впала · +16" : "Ти впав… клікни чарку") : femT.running ? "Femme обирає…" : ""
            font.pixelSize: 12; font.weight: Font.DemiBold; style: Text.Outline; styleColor: "#a0100810"; opacity: rx.hover || rx.phase !== "you" ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 220 } } }
        }
        // сторінка: стара гасне одразу, нова з'являється, коли мазок уже пройшов
        component Page: Item {
            id: pg
            property string page
            readonly property bool cur: rx.toy === page
            property real o: 0
            width: rx.w; height: rx.h; opacity: o; visible: o > 0; enabled: cur
            Component.onCompleted: o = cur ? 1 : 0
            onCurChanged: if (cur) { outA.stop(); inA.restart() } else { inA.stop(); outA.restart() }
            SequentialAnimation { id: inA; PauseAnimation { duration: 480 } NumberAnimation { target: pg; property: "o"; to: 1; duration: 320 } }
            NumberAnimation { id: outA; target: pg; property: "o"; to: 0; duration: 130 }
        }
        component Lab: T { style: Text.Outline; styleColor: "#a0100810"; font.pixelSize: 12; font.weight: Font.DemiBold; color: "#e9c4d2" }
        Page {
            page: "glass"
            Num { x: 20; y: 100; text: Stat.hasBat ? Stat.pct + "%" : "∞"; font.pixelSize: 42; style: Text.Outline; styleColor: "#a0100810" }
            Lab { x: 22; y: 150; text: !Stat.hasBat ? "бездонний келих" : Stat.charging ? "доливаємо" : Stat.ac ? "повен по вінця" : Stat.pct < 20 ? "на денці" : "п'ємо повільно" }
        }
        Page {
            page: "card"
            Item {
                id: card
                width: 170; height: 240; x: (rx.w - width) / 2; y: 88 + 13
                property real turn: rx.back ? 180 : 0
                Behavior on turn { NumberAnimation { duration: 850; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
                property real ax: rx.hover ? Math.max(-1, Math.min(1, (rx.mouseX - 186) / 130)) : 0.35 * Math.sin(idle.a)
                property real ay: rx.hover ? Math.max(-1, Math.min(1, (rx.mouseY - 221) / 130)) : 0.25 * Math.cos(idle.a * 0.8)
                Behavior on ax { SmoothedAnimation { velocity: 5 } } Behavior on ay { SmoothedAnimation { velocity: 5 } }
                NumberAnimation { id: idle; property real a: 0; target: idle; property: "a"; from: 0; to: 5 * Math.PI * 2; duration: 60000; loops: Animation.Infinite; running: rx.toy === "card" && rx.live }
                readonly property bool flip: Math.cos(turn * Math.PI / 180) < 0
                transform: [ Rotation { origin.x: 85; origin.y: 120; axis { x: 0; y: 1; z: 0 } angle: card.turn + card.ax * 15 }, Rotation { origin.x: 85; origin.y: 120; axis { x: 1; y: 0; z: 0 } angle: -card.ay * 13 } ]
                Image { id: face; source: rx.art + "preview1080.png"; sourceClipRect: Qt.rect(1010, 0, 560, 790); visible: false; mipmap: true; asynchronous: true }
                ShaderEffect {
                    anchors.fill: parent
                    property vector2d sz: Qt.vector2d(width, height); property real t: idle.a * 1.9; property real ax: card.flip ? -card.ax : card.ax; property real ay: card.ay
                    property real back: card.flip || face.status !== Image.Ready ? 1 : 0; property real glow: rx.hover ? 1 : 0.35; Behavior on glow { NumberAnimation { duration: 300 } }
                    property color c1: S.accent; property color c2: S.accent2; property var tex: face; property var coin: coinTex
                    fragmentShader: Qt.resolvedUrl("holo.frag.qsb")
                    transform: Scale { origin.x: 85; xScale: card.flip ? -1 : 1 }
                }
                Num { visible: !card.flip; anchors.horizontalCenter: parent.horizontalCenter; y: 199; text: "Femme Soule"; font.pixelSize: 21 }
                Text { visible: card.flip; x: 20; y: 88; width: 130; height: 128; transform: Scale { origin.x: 65; xScale: -1 } text: rx.fate; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; color: "#ffeaf2"; font.family: S.sans; font.pixelSize: 15; font.weight: Font.Medium; lineHeight: 1.12 }
            }
        }
        Page {
            page: "coin"
            Row { x: 18; y: 102; spacing: 8; Coin { anchors.verticalCenter: parent.verticalCenter } Num { text: rx.coins; font.pixelSize: 34; style: Text.Outline; styleColor: "#a0100810" } }
            Num { id: resT; x: 262; width: 90; y: 102; text: rx.res; font.pixelSize: 38; color: rx.res.startsWith("+") ? "#d9ff66" : S.accent; style: Text.Outline; styleColor: "#a0100810"; onTextChanged: if (text) popN.restart()
                  NumberAnimation { id: popN; target: resT; property: "scale"; from: 0.2; to: 1; duration: 520; easing.type: Easing.OutBack } }
        }
        Page {
            page: "music"
            readonly property var pl: Stat.player
            Num { x: 20; y: 99; width: 332; horizontalAlignment: Text.AlignLeft; elide: Text.ElideRight; textFormat: Text.PlainText; font.family: S.dot; font.weight: Skin.headW; font.pixelSize: 17; text: parent.pl && parent.pl.trackTitle ? parent.pl.trackTitle : "Зіграй на пляшках"; style: Text.Outline; styleColor: "#a0100810" }
        }
        Page {
            page: "timer"
            Num { width: rx.w; y: 208; text: rx.leftText; font.pixelSize: 40; style: Text.Outline; styleColor: "#c01a0a14" }
            Lab { x: 20; y: 102; text: rx.end > 0 ? "останнє замовлення" : "налити на" }
        }
        // вкладки
        Row {
            x: 3; y: 361; spacing: 3
            Repeater { model: rx.toys; Brush { required property var modelData; readonly property bool cur: rx.toy === modelData.id; width: 58.5; height: 25; text: modelData.n; ink: cur ? S.accent : "#e0251019"; fg: cur ? "#1a0610" : "#f3d3df"; onHit: if (!cur) { rx.show(modelData.id); Sh.tool(["sfx", "tab:toy"]) } } }
        }
        Lab { anchors.horizontalCenter: parent.horizontalCenter; y: 389; font.pixelSize: 11; font.weight: Font.Medium; text: rx.end > 0 && rx.toy === "timer" ? "клік — скасувати" : rx.toys[rx.idx].h; opacity: rx.hover ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 220 } } }
}
