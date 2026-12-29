import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Верхня панель: скляні «бульбашки», що звисають від краю екрана.
//  лого · трей · згорнуті · хвилька+гучність+мікрофон | робочі столи 1–10 | батарея (+t° CPU RAM) · буфер, мережа, BT · годинник · мова · дзвіночок
//  Лого Arch:  ЛКМ — бокова панель   СКМ — режим живлення   ПКМ — меню системи
//  Усе з цифрами має сталу ширину (slot), тож панель ніколи не «їздить».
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
        mask: Region { Region { item: left } Region { item: mid } Region { item: right } }

        component Bubble: Item {
            id: bb
            default property alias items: row.data
            property real side: 20                 // місце під похилі боки
            height: S.barH
            width: row.implicitWidth + side * 2
            Glass { hang: 1; tint: S.glassBar; glow: S.a(S.accent, 0.95); rim: 0.9; lens: 6 }
            Row { id: row; x: bb.side; height: parent.height }
        }
        // іконка + текст. slot — найширший можливий текст: місце під нього зайняте завжди
        component Item1: Item {
            id: it
            property string icon: ""
            property string text: ""
            property string slot: ""
            property bool dim: false
            property real big: 1
            property real pad: 8 * S.k
            property color tint: dim ? S.sub : S.text
            signal clicked(var mouse)
            signal wheel(real d)
            readonly property bool hovered: ma.containsMouse
            height: S.barH
            width: r.width + pad * 2
            TextMetrics { id: tm; font: tx.font; text: it.slot }
            Row {
                id: r; anchors.centerIn: parent; anchors.verticalCenterOffset: -1; spacing: 6 * S.k
                scale: ma.pressed ? 0.92 : 1
                Behavior on scale { NumberAnimation { duration: S.fast; easing.type: Easing.OutQuint } }
                Ic {
                    visible: it.icon !== ""; text: it.icon; width: Math.round(it.big * 20 * S.k); anchors.verticalCenter: parent.verticalCenter
                    font.pixelSize: Math.round(it.big * 18 * S.k); color: ma.containsMouse ? S.accent : it.tint
                    Behavior on color { ColorAnimation { duration: 180 } }
                }
                T {
                    id: tx
                    visible: it.text !== "" || it.slot !== ""; text: it.text; anchors.verticalCenter: parent.verticalCenter
                    width: it.slot !== "" ? Math.ceil(tm.advanceWidth) + 1 : implicitWidth
                    font.pixelSize: Math.round(14 * S.k); font.features: ({ "tnum": 1 }); font.weight: Font.DemiBold; elide: Text.ElideNone
                    color: ma.containsMouse ? S.accent : it.tint
                    Behavior on color { ColorAnimation { duration: 180 } }
                }
            }
            MouseArea {
                id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: m => it.clicked(m)
                onWheel: w => it.wheel(w.angleDelta.y > 0 ? 1 : -1)
            }
        }

        // ═════════ ліворуч ═════════
        Row {
            id: left
            x: 4; height: parent.height; spacing: 2
            Bubble {
                side: 14
                Item1 {
                    icon: "󰣇"; big: 1.2; tint: S.accent
                    onClicked: m => {
                        if (m.button === Qt.LeftButton) Sh.toggle("dash")
                        else if (m.button === Qt.MiddleButton) Sh.powerModes(10)
                        else Sh.archMenu(10)
                    }
                }
            }
            Bubble {
                visible: tray.count > 0
                Repeater {
                    id: tray
                    model: SystemTray.items
                    Item {
                        id: ti
                        required property var modelData
                        width: 30 * S.k; height: S.barH
                        Image {
                            anchors.centerIn: parent; anchors.verticalCenterOffset: -1; width: Math.round(20 * S.k); height: width
                            source: ti.modelData.icon; sourceSize: Qt.size(48, 48); asynchronous: true; smooth: true; mipmap: true
                            scale: tma.containsMouse ? 1.14 : 1
                            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }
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
                visible: Hyprland.workspaces.values.some(w => w.name === "special:minimized" && w.toplevels.values.length > 0)
                Item1 {
                    readonly property var mws: Hyprland.workspaces.values.find(w => w.name === "special:minimized") || null
                    readonly property var wins: mws ? mws.toplevels.values : []
                    icon: "󰖰"; text: String(wins.length); slot: "00"
                    onClicked: m => {
                        if (m.button === Qt.LeftButton && wins.length === 1) { Sh.tool(["minimize", "restore"]); return }
                        Sh.menu("min", "Згорнуті вікна", wins.map(w => ({ icon: "󰖯", text: w.title, act: () => Sh.tool(["minimize", "restore", w.address]) })), mapToItem(null, 0, 0).x)
                    }
                }
            }
            Bubble {
                Item {                              // хвилька: місце під неї стале, у тиші — рівний ряд крапок
                    visible: S.user["ui.wave"] !== false
                    width: 14 * 5 * S.k + 8; height: S.barH
                    Row {
                        x: 2; height: parent.height - 2; spacing: 2 * S.k
                        Repeater { model: 14
                            Rectangle { required property int index
                                readonly property real v: Math.min(1, (Stat.wave[index] || 0) / 100)
                                width: 3 * S.k; radius: width / 2; anchors.verticalCenter: parent.verticalCenter
                                color: S.accent; opacity: 0.45 + 0.55 * v
                                height: width + v * (S.barH * 0.52 - width)
                                Behavior on height { NumberAnimation { duration: 70 } } } }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Sh.popup("audio") }
                }
                Item1 {
                    icon: Stat.volIcon; text: Math.round(Stat.vol * 100) + "%"; slot: "100%"; dim: Stat.muted
                    onClicked: m => m.button === Qt.LeftButton ? Sh.popup("audio") : Stat.mute()
                    onWheel: d => Stat.setVol(Stat.vol + d * 0.05)
                }
                Item1 {
                    icon: Stat.micMuted ? "󰍭" : "󰍬"; text: Math.round(Stat.micVol * 100) + "%"; slot: "100%"; dim: Stat.micMuted
                    onClicked: m => m.button === Qt.LeftButton ? Sh.popup("audio") : Stat.muteMic()
                    onWheel: d => Stat.setMic(Stat.micVol + d * 0.05)
                }
            }
        }

        // ═════════ робочі столи ═════════
        Bubble {
            id: mid
            anchors.horizontalCenter: parent.horizontalCenter
            Item {
                id: wsBox
                readonly property var mon: Hyprland.monitors.values.find(m => m.name === bar.modelData.name) || null
                readonly property int cur: mon && mon.activeWorkspace ? mon.activeWorkspace.id : 0
                readonly property real cell: Math.round(31 * S.k)
                width: 10 * cell; height: S.barH
                // «крапля»: край у бік руху біжить швидше, тож вона витягується й збирається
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
                    x: x1 + 1; width: Math.max(wsBox.cell - 2, x2 - x1 - 2); y: 6; height: S.barH - 13
                    opacity: wsBox.cur >= 1 && wsBox.cur <= 10 ? 1 : 0
                    Rectangle {
                        anchors.fill: parent; radius: 11
                        gradient: Gradient { GradientStop { position: 0; color: S.a(S.accent2, 0.16) } GradientStop { position: 1; color: S.a(S.accent2, 0.46) } }
                        Glass { rim: 0.95; lens: 4; glow: S.a(S.accent2, 0.5) }
                    }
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
                        T {
                            anchors.fill: parent; anchors.bottomMargin: 2; horizontalAlignment: Text.AlignHCenter
                            text: String(wsi.index + 1); font.pixelSize: Math.round(15 * S.k); font.weight: Font.DemiBold; font.features: ({ "tnum": 1 })
                            color: wsi.act ? "#ffffff" : wsi.ws && wsi.ws.urgent ? S.warn : wm.containsMouse ? S.accent : wsi.busy ? S.text : S.a(S.text, 0.36)
                            Behavior on color { ColorAnimation { duration: 220 } }
                        }
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter; y: S.barH - 10; width: wsi.busy && !wsi.act ? 5 : 0; height: 2; radius: 1; color: S.accent2
                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                        }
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
            anchors.right: parent.right; anchors.rightMargin: 4; height: parent.height; spacing: 2
            Bubble {
                HoverHandler { id: hh; onHoveredChanged: { if (hovered) { Stat.watchers++; drawer.want = true } else { Stat.watchers--; closeT.restart() } } }
                Timer { id: closeT; interval: 260; onTriggered: if (!hh.hovered) drawer.want = false }
                Item {                              // при наведенні плавно висуваються температура, процесор і пам'ять
                    id: drawer
                    property bool want: false
                    clip: true; height: S.barH
                    width: want ? hw.implicitWidth : 0
                    Behavior on width { NumberAnimation { duration: 380; easing.type: Easing.OutQuint } }
                    Row {
                        id: hw; anchors.right: parent.right; height: parent.height
                        opacity: drawer.want ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: drawer.want ? 320 : 120 } }
                        Item1 { icon: "󰔏"; text: Stat.temp + "°"; slot: "100°"; tint: Stat.temp > 85 ? S.warn : S.text; onClicked: Sh.popup("sys") }
                        Item1 { icon: "󰻠"; text: Stat.cpu + "%"; slot: "100%"; onClicked: Sh.popup("sys") }
                        Item1 { icon: "󰍛"; text: Stat.ram + "%"; slot: "100%"; onClicked: Sh.popup("sys") }
                    }
                }
                Item1 { visible: !Stat.hasBat; icon: "󰓅"; onClicked: Sh.popup("sys") }
                Item1 { visible: Stat.hasBat; icon: Stat.batIcon; text: Stat.pct + "%"; slot: "100%"; tint: Stat.pct <= 15 && !Stat.ac ? S.warn : S.text; onClicked: Sh.popup("sys") }
            }
            Bubble {
                Item1 { visible: Sh.usb; icon: "󱊞"; onClicked: Sh.popup("dev") }
                Item1 { icon: "󰅌"; onClicked: Sh.clipboard() }
                Item1 { icon: Stat.netIcon; dim: !Stat.online; onClicked: m => m.button === Qt.LeftButton ? Sh.popup("net") : Sh.settings(13, "") }
                Item1 { icon: Stat.btIcon; dim: !Stat.btOn; onClicked: m => m.button === Qt.LeftButton ? Sh.popup("bt") : (Stat.bt ? Stat.bt.enabled = !Stat.bt.enabled : 0) }
            }
            Bubble {
                Item {
                    width: clkR.width + 8 * S.k; height: S.barH
                    SystemClock { id: clk; precision: S.user["time.clock"] === "hms" ? SystemClock.Seconds : SystemClock.Minutes }
                    Row {
                        id: clkR; anchors.centerIn: parent; anchors.verticalCenterOffset: -1; spacing: 8 * S.k
                        Ic { text: "󰥔"; font.pixelSize: Math.round(17 * S.k); color: S.accent; anchors.verticalCenter: parent.verticalCenter }
                        T { visible: S.user["time.clock"] === "date"; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Math.round(14 * S.k); font.weight: Font.DemiBold
                            text: ["нд", "пн", "вт", "ср", "чт", "пт", "сб"][clk.date.getDay()] + " " + Qt.formatDateTime(clk.date, "dd.MM") }
                        Digits {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Qt.formatDateTime(clk.date, S.user["time.clock"] === "hms" ? "HH:mm:ss" : "HH:mm")
                            size: Math.round(21 * S.k); color: cm.containsMouse ? S.accent : S.text
                        }
                    }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Sh.popup("cal") }
                }
            }
            Bubble {
                Item1 { text: Stat.lang; slot: "WW"; pad: 4 * S.k; onClicked: Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]) }
            }
            Bubble {
                side: 16
                Item1 {
                    icon: Sh.dnd ? "󰂛" : "󰂚"; dim: Sh.dnd; big: 1.08
                    onClicked: m => { if (m.button === Qt.LeftButton) Sh.toggle("notifs"); else Sh.dnd = !Sh.dnd }
                    Rectangle { visible: Sh.unread > 0; width: 8; height: 8; radius: 4; color: S.accent2; x: parent.width - 14 * S.k; y: 9 * S.k }
                }
            }
        }
        TrayMenu { id: trayMenu; win: bar }
    }
}
