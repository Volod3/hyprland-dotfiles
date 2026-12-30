import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import QtQuick
import QtQuick.Effects

// ═══════════════════════════════════════════════════════════════════
//  Верхня панель: «бульбашки», що звисають від краю екрана (вигляд колишнього waybar).
//  лого · трей · згорнуті · хвилька+гучність+мікрофон | робочі столи 1–10 | батарея (+t° CPU RAM при наведенні) · буфер, мережа, BT · годинник · мова · дзвіночок
//  Лого системи:  ЛКМ — бокова панель   СКМ — режим живлення   ПКМ — меню системи
//  Звук:       ЛКМ — вимкнути / увімкнути   ПКМ — вікно звуку   коліщатко — гучність   хвилька — вікно звуку
//  Шрифт моноширинний: цифри не «їздять», а вміст завжди рівно посередині своєї бульбашки.
// ═══════════════════════════════════════════════════════════════════
Variants {
    model: Sh.screens
    PanelWindow {
        id: bar
        required property var modelData
        screen: modelData
        anchors { top: true; left: true; right: true }
        implicitHeight: S.barH
        exclusiveZone: S.barH
        color: "transparent"
        WlrLayershell.namespace: "nshell-bar"
        WlrLayershell.layer: WlrLayer.Top
        // midHit, а не mid: бульбашка з'являється зсувом (fall), і область рахувалась, поки вона ще над краєм екрана, — кліки по столах не доходили
        mask: Region { Region { item: left } Region { item: midHit } Region { item: right } }
        Item { id: midHit; x: mid.x; width: mid.width; height: S.barH }
        // розмиті шпалери під склом: маленька картинка на всі бульбашки (розмиття Hyprland під панеллю вимкнено — воно коштувало пів відеочіпа)
        Image { id: strip; source: S.glass && S.theme.preview ? "file://" + S.theme.preview : ""; sourceSize: Qt.size(120, 68); visible: false; asynchronous: true; retainWhileLoading: true; smooth: true }
        function u(n) { return Math.round(n * S.k) }          // усі розміри — цілі пікселі

        component Bubble: Item {
            id: bb
            default property alias items: row.data
            property int side: bar.u(24)                       // місце під похилі боки
            height: S.barH
            width: row.width + side * 2
            property int order: 0                              // черга появи: бульбашки по одній «випадають» з краю екрана
            property real fall: 0
            transform: Translate { y: -(1 - bb.fall) * (S.barH + 4) }
            SequentialAnimation {
                id: fallA
                PropertyAction { target: bb; property: "fall"; value: 0 }
                PauseAnimation { duration: 60 + bb.order * 70 }
                NumberAnimation { target: bb; property: "fall"; to: 1; duration: 700; easing.type: Easing.OutQuint }
            }
            Component.onCompleted: fallA.start()
            onVisibleChanged: if (visible) fallA.restart()
            ShaderEffect {
                anchors.fill: parent; visible: S.glass && S.glassBar.a < 0.95 && strip.status === Image.Ready
                property vector2d sz: Qt.vector2d(width, height); property vector2d scr: Qt.vector2d(bar.width, bar.screen.height); property vector2d tex: Qt.vector2d(strip.implicitWidth, strip.implicitHeight); property real x0: bb.x + (bb.parent ? bb.parent.x : 0); property var src: strip
                fragmentShader: Qt.resolvedUrl("strip.frag.qsb")
            }
            Glass {
                hang: 1; ox: bb.x + (bb.parent ? bb.parent.x : 0); tint: S.glassBar; glow: S.a(S.accent, 0.95); rim: 0.9; lens: 6
                mouse: Qt.vector2d(bb.mx - bb.x - (bb.parent ? bb.parent.x : 0), bb.my)
                lit: bh.hovered ? 1 : 0
                Behavior on lit { NumberAnimation { duration: 300; easing.type: Easing.OutQuad } }
            }
            // курсор — у координатах панелі: бульбашка розсувається під ним, а світло лишається на місці; пішов — світло гасне там, де було
            property real mx: -999; property real my: 0
            readonly property bool over: bh.hovered
            HoverHandler { id: bh; onPointChanged: if (hovered) { bb.mx = point.scenePosition.x; bb.my = point.scenePosition.y } }
            property Item hot: null                            // кнопка під курсором
            property bool rigid: false                         // бульбашка саме розсувається — підсвітка їде разом із кнопкою, без пружини
            Binding { target: dr; property: "gx"; value: bb.hot ? bb.hot.x + bb.hot.ox : 0; when: bb.hot !== null; restoreMode: Binding.RestoreNone }
            Binding { target: dr; property: "gw"; value: bb.hot ? bb.hot.width : 0; when: bb.hot !== null; restoreMode: Binding.RestoreNone }
            Rectangle {                                        // крапля світла переїжджає від кнопки до кнопки
                id: dr
                property real gx: 0; property real gw: 20
                property bool seen: opacity > 0.02
                x: row.x + gx + 1; width: gw - 2; y: bar.u(5); height: S.barH - bar.u(13); radius: height * 0.42
                color: S.a(S.text, 0.12); opacity: bb.hot && row.children.length > 1 ? (bb.hot.shown ?? 1) : 0; visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 200 } }
                Behavior on gx { enabled: dr.seen && !bb.rigid; SpringAnimation { spring: 5; damping: 0.36; epsilon: 0.2 } }
                Behavior on gw { enabled: dr.seen && !bb.rigid; SpringAnimation { spring: 5; damping: 0.4; epsilon: 0.2 } }
                Glass { rim: 0.5; lens: 5 }
            }
            Row { id: row; x: bb.side; height: parent.height }
        }
        // іконка + текст
        component Cell: Item {
            id: it
            property string icon: ""
            property string text: ""
            property bool dim: false
            property int isz: 18
            property int pad: bar.u(7)
            property color tint: dim ? S.a(S.text, 0.45) : S.text
            property alias glyph: ic
            property string widest: ""         // найширший звичайний вміст («88%»): місце під нього стале, сусіди не їздять
            property string time: ""           // годинник: цифри шрифтом Nothing (крапковий), кожна у своїй клітинці
            property bool still: false         // без анімації ширини
            property real shown: 1             // наскільки кнопка вже проступила: підсвітка не випереджає її
            property real ox: 0                // зсув відносно ряду бульбашки, якщо кнопка лежить глибше
            property Item bub: parent ? parent.parent : null
            signal clicked(var mouse)
            signal wheel(real d)
            height: S.barH
            width: r.width + pad * 2
            Behavior on width { enabled: it.visible && !it.still; NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
            Row {
                id: r
                anchors.centerIn: parent; anchors.verticalCenterOffset: -1; spacing: bar.u(6)
                scale: ma.pressed ? 0.9 : 1
                Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                Ic {
                    id: ic
                    visible: it.icon !== ""; text: it.icon; font.pixelSize: bar.u(it.isz); anchors.verticalCenter: parent.verticalCenter
                    color: ma.containsMouse ? S.accent : it.tint
                    Behavior on color { ColorAnimation { duration: 220 } }
                    property real pop: 1               // стан змінився (гучність, мережа, BT) — іконка пружинить
                    scale: pop
                    Behavior on scale { enabled: !popA.running; SpringAnimation { spring: 5; damping: 0.24; epsilon: 0.004 } }
                    onTextChanged: if (it.visible) popA.restart()
                    NumberAnimation { id: popA; target: ic; property: "pop"; from: 0.55; to: 1; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2.6 }
                }
                BarText {
                    id: lbl
                    visible: it.text !== ""; text: it.text; anchors.verticalCenter: parent.verticalCenter
                    width: Math.ceil(Math.max(implicitWidth, it.widest ? wm0.advanceWidth : 0)); horizontalAlignment: Text.AlignRight
                    color: ma.containsMouse ? S.accent : it.tint
                    Behavior on color { ColorAnimation { duration: 220 } }
                    TextMetrics { id: wm0; font: lbl.font; text: it.widest }
                }
                Loader {
                    active: it.time !== ""; visible: active; anchors.verticalCenter: parent.verticalCenter
                    sourceComponent: Digits { text: it.time; size: bar.u(doto ? 23 : 20); color: ma.containsMouse ? S.accent : it.tint; Behavior on color { ColorAnimation { duration: 220 } } }
                }
            }
            MouseArea {
                id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onContainsMouseChanged: { const b = it.bub; if (b && b.hot !== undefined) { if (containsMouse) b.hot = it; else if (b.hot === it) b.hot = null } }
                onClicked: m => it.clicked(m)
                onWheel: w => it.wheel(w.angleDelta.y > 0 ? 1 : -1)
            }
        }
        component BarText: Text {
            readonly property bool led: S.nothing && !S.user["ui.font_bar"] && !/[а-яёіїєґ]/i.test(text)      // Nothing: цифри з крапок
            color: S.text; font.family: led ? "Doto" : S.barFont; font.pixelSize: bar.u(led ? 18 : 15 * (S.user["ui.font_bar"] ? 1 : Skin.sansK)); font.weight: led ? Font.Black : S.barFont.startsWith("JetBrains") ? Font.ExtraBold : S.barFont === "Fira Sans Condensed" || S.barFont === "Play" ? Font.Bold : 640; font.features: ({ "tnum": 1 })
            textFormat: Text.PlainText; verticalAlignment: Text.AlignVCenter
        }

        // ═════════ ліворуч ═════════
        Row {
            id: left
            height: parent.height
            Bubble {
                Cell {
                    icon: Distro.glyph; isz: 19; pad: bar.u(4)       // логотип твого дистрибутива (shared/Distro.qml)
                    onClicked: m => {
                        if (m.button === Qt.LeftButton) Sh.toggle("dash")
                        else if (m.button === Qt.MiddleButton) Sh.powerModes(10)
                        else Sh.archMenu(10)
                    }
                }
            }
            Bubble {
                order: 1
                visible: tray.count > 0
                Repeater {
                    id: tray
                    model: SystemTray.items
                    Item {
                        id: ti
                        required property var modelData
                        width: bar.u(30); height: S.barH
                        Image {
                            anchors.centerIn: parent; anchors.verticalCenterOffset: -1; width: bar.u(19); height: width
                            source: ti.modelData.icon; sourceSize: Qt.size(48, 48); smooth: true; mipmap: true
                            layer.enabled: S.nothing && !tma.containsMouse; layer.effect: MultiEffect { saturation: -1; brightness: 0.12 }      // Nothing: значки сірі, колір — під курсором
                            scale: tma.pressed ? 0.9 : tma.containsMouse ? 1.14 : 1
                            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                        }
                        MouseArea {
                            id: tma
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            onClicked: m => {
                                if (m.button === Qt.MiddleButton) ti.modelData.secondaryActivate()
                                else if (m.button === Qt.LeftButton && !ti.modelData.onlyMenu) ti.modelData.activate()
                                else if (ti.modelData.hasMenu) { trayMenu.x = ti.mapToItem(null, 0, 0).x; trayMenu.item = ti.modelData; trayMenu.show() }
                            }
                            onWheel: w => ti.modelData.scroll(w.angleDelta.y / 120, false)
                        }
                    }
                }
            }
            Bubble {                                // згорнуті вікна (Win+H)
                order: 2
                visible: Hyprland.workspaces.values.some(w => w.name === "special:minimized" && w.toplevels.values.length > 0)
                Cell {
                    readonly property var mws: Hyprland.workspaces.values.find(w => w.name === "special:minimized") || null
                    readonly property var wins: mws ? mws.toplevels.values : []
                    icon: "󰖰"; text: String(wins.length); tint: S.accent
                    onClicked: m => {
                        if (m.button === Qt.LeftButton && wins.length === 1) { Sh.tool(["minimize", "restore"]); return }
                        Sh.menu("min", Tr.t("Згорнуті вікна"), wins.map(w => ({ icon: "󰖯", text: w.title, act: () => Sh.tool(["minimize", "restore", w.address]) })), mapToItem(null, 0, 0).x)
                    }
                }
            }
            Bubble {
                order: 2
                Item {                              // хвилька: 14 смужок від низу, у тиші — рівна лінія; місце під неї стале
                    id: wv
                    readonly property int bw: bar.u(7)
                    visible: S.user["ui.wave"] !== false
                    width: 14 * (bw + 2) - 2 + bar.u(14); height: S.barH
                    Repeater { model: 14
                        Rectangle {
                            required property int index
                            readonly property real v: Math.min(1, (Stat.wave[index] || 0) / 100)
                            visible: !S.nothing
                            x: bar.u(7) + index * (wv.bw + 2); width: wv.bw; radius: 1.5; color: S.accent
                            y: Math.round(S.barH * 0.68) - height; height: 2 + v * S.barH * 0.44
                            Behavior on height { NumberAnimation { duration: 55 } }
                        }
                    }
                    Repeater { model: S.nothing ? 14 * 5 : 0          // Nothing: та сама хвилька, але діодами
                        Rectangle {
                            required property int index
                            readonly property int col: index % 14
                            readonly property int row: Math.floor(index / 14)
                            readonly property real v: Math.max(0, Math.min(1, (Stat.wave[col] || 0) / 100 * 6 - row + (row ? 0 : 1)))
                            width: bar.u(4); height: width; radius: width / 2; x: bar.u(7) + col * (wv.bw + 2) + (wv.bw - width) / 2; y: Math.round(S.barH * 0.68) - bar.u(5) - row * bar.u(6)
                            color: row === 4 ? S.red : S.text; opacity: (row ? 0.07 : 0.16) + (row ? 0.93 : 0.62) * v
                            Behavior on opacity { NumberAnimation { duration: 80 } }
                        }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Sh.popup("audio") }
                }
                Cell {
                    icon: Stat.volIcon; text: Math.round(Stat.vol * 100) + "%"; widest: "88%"; dim: Stat.muted
                    onClicked: m => m.button === Qt.LeftButton ? Stat.mute() : Sh.popup("audio")
                    onWheel: d => Stat.setVol(Stat.vol + d * 0.05)
                }
                Cell {
                    visible: Hw.mic
                    icon: Stat.micMuted ? "󰍭" : "󰍬"; text: Math.round(Stat.micVol * 100) + "%"; widest: "88%"; dim: Stat.micMuted
                    onClicked: m => m.button === Qt.LeftButton ? Stat.muteMic() : Sh.popup("audio")
                    onWheel: d => Stat.setMic(Stat.micVol + d * 0.05)
                }
            }
        }

        // ═════════ робочі столи ═════════
        Bubble {
            id: mid; order: 3
            side: bar.u(30)
            x: Math.round((parent.width - width) / 2)
            Item {
                id: wsBox
                readonly property var mon: Hyprland.monitors.values.find(m => m.name === bar.modelData.name) || null
                readonly property int cur: mon && mon.activeWorkspace ? mon.activeWorkspace.id : 0
                readonly property int cell: Math.max(bar.u(19), Math.min(bar.u(32), Math.floor((bar.width - 2 * Math.max(left.width, right.width) - mid.side * 2 - 12) / 10)))      // вузький екран — столи тісніше, нічого не налазить
                width: 10 * cell; height: S.barH
                // підсвітка поточного столу. Край у бік руху біжить швидше — вона витягується й збирається
                Item {
                    id: drop
                    property int at: Math.max(1, Math.min(10, wsBox.cur))
                    property int was: at
                    property real x1: (at - 1) * wsBox.cell
                    property real x2: at * wsBox.cell
                    property bool fwd: true
                    onAtChanged: { fwd = at > was; was = at }
                    Behavior on x1 { NumberAnimation { duration: drop.fwd ? 420 : 240; easing.type: Easing.OutQuint } }
                    Behavior on x2 { NumberAnimation { duration: drop.fwd ? 240 : 420; easing.type: Easing.OutQuint } }
                    x: x1; width: Math.max(wsBox.cell, x2 - x1); y: bar.u(5); height: S.barH - y - 2
                    opacity: wsBox.cur >= 1 && wsBox.cur <= 10 ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    Rectangle { visible: S.nothing; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 10; width: Math.max(5, parent.width - wsBox.cell + 5); height: 5; radius: 2.5; color: S.red }      // Nothing: лише червоний діод, що перебігає
                    Rectangle { visible: !S.nothing; anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: S.a(S.accent2, 0) } GradientStop { position: 1; color: S.a(S.accent2, 0.36) } } }
                    Rectangle { visible: !S.nothing; width: parent.width; height: 3; radius: 1.5; anchors.bottom: parent.bottom; color: S.accent2 }
                }
                Repeater {
                    model: 10
                    Item {
                        id: wsi
                        required property int index
                        readonly property var ws: Hyprland.workspaces.values.find(w => w.id === index + 1) || null
                        readonly property bool act: wsBox.cur === index + 1
                        readonly property bool busy: !!ws && ws.toplevels.values.length > 0
                        x: index * wsBox.cell; width: wsBox.cell; height: S.barH
                        BarText {
                            anchors.fill: parent; anchors.bottomMargin: 2; horizontalAlignment: Text.AlignHCenter
                            text: String(wsi.index + 1)
                            color: wsi.act ? (S.nothing ? S.text : S.accent2) : wsi.ws && wsi.ws.urgent ? S.warn : wm.containsMouse ? S.accent : S.a(S.text, wsi.busy ? 0.9 : 0.38)
                            Behavior on color { ColorAnimation { duration: 240 } }
                            scale: wm.pressed ? 0.82 : wsi.act ? 1.12 : wm.containsMouse ? 1.08 : 1
                            Behavior on scale { SpringAnimation { spring: 4.5; damping: 0.25; epsilon: 0.004 } }
                        }
                        Rectangle { visible: S.nothing && wsi.busy && !wsi.act; anchors.horizontalCenter: parent.horizontalCenter; y: S.barH - 9; width: 3; height: 3; radius: 1.5; color: S.a(S.text, 0.45) }
                        MouseArea {
                            id: wm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = " + (wsi.index + 1) + " })")
                            onWheel: w => Hyprland.dispatch("hl.dsp.focus({ workspace = \"e" + (w.angleDelta.y > 0 ? "-1" : "+1") + "\" })")
                        }
                    }
                }
            }
        }

        // ═════════ праворуч ═════════
        Row {
            id: right
            anchors.right: parent.right; height: parent.height
            Bubble {
                id: bat; order: 4
                rigid: dwA.running
                onOverChanged: { if (over) { Stat.watchers++; drawer.want = true } else { Stat.watchers--; closeT.restart() } }      // уся бульбашка, з похилими краями
                Timer { id: closeT; interval: 260; onTriggered: if (!bat.over) drawer.want = false }
                Item {                              // при наведенні виїжджають температура, процесор і пам'ять — разом із краєм бульбашки, як у waybar
                    id: drawer
                    property bool want: false
                    // скільки показників улізе, не зачепивши робочі столи
                    readonly property real room: bar.width - mid.x - mid.width - 4 - bat.side * 2 - batC.width - b2.width - b3.width - b4.width - b5.width
                    readonly property int fit: room >= c1.width + c2.width + c3.width ? 3 : room >= c1.width + c2.width ? 2 : room >= c1.width ? 1 : 0
                    readonly property real full: (fit > 0 ? c1.width : 0) + (fit > 1 ? c2.width : 0) + (fit > 2 ? c3.width : 0)
                    height: S.barH
                    width: want ? full : 0
                    visible: width > 0
                    Behavior on width { NumberAnimation { id: dwA; duration: drawer.want ? 820 : 640; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.32, 0.02, 0.12, 1, 1, 1] } }      // м'який старт і довге гальмування
                    // показники стоять на місці, а край бульбашки, від'їжджаючи, відкриває їх по одному
                    component Load: Cell {
                        still: true; pad: bar.u(4); widest: "88%"; bub: bat; ox: drawer.x + drow.x
                        // проступає, лише коли вже цілий усередині бульбашки (запас — її похилий бік): цифри ніколи не обрізані
                        readonly property real seen: Math.max(0, Math.min(1, 1 + (drow.x + x + 1) / bar.u(18)))
                        opacity: seen; shown: seen
                        onClicked: Sh.popup("sys")
                    }
                    Row {
                        id: drow
                        height: parent.height; x: drawer.width - drawer.full
                        Load { id: c1; widest: "88°"; icon: "󰔏"; text: Math.min(99, Stat.temp) + "°"; tint: Stat.temp >= 88 ? S.warn : Stat.temp >= 75 ? S.accent2 : S.text }
                        Load { id: c2; visible: drawer.fit > 1; icon: "\uf4bc"; text: Math.min(99, Stat.cpu) + "%"; tint: Stat.cpu >= 90 ? S.warn : S.text }
                        Load { id: c3; visible: drawer.fit > 2; icon: "\uefc5"; text: Math.min(99, Stat.ram) + "%"; tint: Stat.ram >= 90 ? S.warn : S.text }
                    }
                }
                Cell { visible: !Stat.hasBat; icon: "󰓅"; onClicked: Sh.popup("sys") }
                Cell { id: batC; visible: Stat.hasBat; icon: Stat.batIcon; text: Stat.pct + "%"; widest: "88%"; tint: Stat.pct <= 15 && !Stat.ac ? S.warn : S.text; onClicked: Sh.popup("sys") }
            }
            Bubble {
                id: b2; order: 5
                Cell { visible: Sh.usb; icon: "󱊞"; tint: S.accent; onClicked: Sh.popup("dev") }
                Cell { icon: "󰅌"; onClicked: Sh.clipboard() }
                Cell { visible: Hw.net; icon: Stat.netIcon; dim: !Stat.online; onClicked: m => m.button === Qt.LeftButton ? Sh.popup("net") : Sh.settings(13, "") }
                Cell { visible: Hw.bt; icon: Stat.btIcon; dim: !Stat.btOn; tint: dim ? S.a(S.text, 0.45) : Stat.btDev ? S.accent : S.text; onClicked: m => m.button === Qt.LeftButton ? Sh.popup("bt") : (Stat.bt ? Stat.bt.enabled = !Stat.bt.enabled : 0) }
            }
            Bubble {
                id: b3; order: 6
                Cell {
                    SystemClock { id: clk; precision: S.user["time.clock"] === "hms" ? SystemClock.Seconds : SystemClock.Minutes }
                    icon: "󰥔"
                    text: (S.user["time.clock"] === "date" ? [Tr.t("нд"), Tr.t("пн"), Tr.t("вт"), Tr.t("ср"), Tr.t("чт"), Tr.t("пт"), Tr.t("сб")][clk.date.getDay()] + " " + Qt.formatDateTime(clk.date, "dd.MM") : "")
                    time: Qt.formatDateTime(clk.date, S.user["time.clock"] === "hms" ? "HH:mm:ss" : "HH:mm")
                    onClicked: Sh.popup("cal")
                }
            }
            Bubble { id: b4; order: 7; Cell { text: Stat.lang; pad: bar.u(4); onClicked: Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]) } }
            Bubble {
                id: b5; order: 8
                Cell {
                    id: bell
                    pad: bar.u(4); isz: 19
                    icon: Sh.dnd ? "󰂛" : Sh.unread > 0 ? "󱅫" : "󰂚"; dim: Sh.dnd; tint: dim ? S.a(S.text, 0.45) : Sh.unread > 0 ? S.accent2 : S.text
                    onClicked: m => { if (m.button === Qt.LeftButton) Sh.toggle("notifs"); else Sh.dnd = !Sh.dnd }
                    Connections { target: Sh; function onUnreadChanged() { if (Sh.unread > 0 && !Sh.dnd) ring.restart() } }
                    SequentialAnimation {           // нове сповіщення — дзвіночок хитнувся
                        id: ring
                        NumberAnimation { target: bell.glyph; property: "rotation"; to: 16; duration: 90; easing.type: Easing.OutQuad }
                        NumberAnimation { target: bell.glyph; property: "rotation"; to: -13; duration: 140; easing.type: Easing.InOutQuad }
                        NumberAnimation { target: bell.glyph; property: "rotation"; to: 8; duration: 140; easing.type: Easing.InOutQuad }
                        NumberAnimation { target: bell.glyph; property: "rotation"; to: 0; duration: 260; easing.type: Easing.OutBack }
                    }
                }
            }
        }
        TrayMenu { id: trayMenu; win: bar }
    }
}
