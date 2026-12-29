import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Services.Mpris
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Верхня панель. лого · трей · звук | робочі столи | батарея · буфер, мережа, Bluetooth · годинник · мова, сповіщення
//  Лого Arch:  ЛКМ — бокова панель   СКМ — режим живлення   ПКМ — меню системи
// ═══════════════════════════════════════════════════════════════════
Variants {
    model: Sh.screens
    PanelWindow {
        id: bar
        required property var modelData
        screen: modelData
        anchors { top: true; left: true; right: true }
        implicitHeight: S.barH + 6
        exclusiveZone: S.barH + 6
        color: "transparent"
        WlrLayershell.namespace: "nshell-bar"
        WlrLayershell.layer: WlrLayer.Top
        mask: Region { Region { item: left } Region { item: mid } Region { item: right } }

        component Island: Rectangle {
            default property alias items: row.data
            property alias spacing: row.spacing
            y: 6; height: S.barH; radius: height / 2
            width: row.implicitWidth + 10
            color: S.panel
            border.width: 1; border.color: S.line
            clip: true
            Behavior on width { NumberAnimation { duration: S.mid; easing.type: Easing.OutQuint } }
            Row { id: row; x: 5; height: parent.height; spacing: 0 }
        }
        // елемент острівця: іконка + текст, клік / коліщатко
        component Item1: Rectangle {
            id: it
            property string icon: ""
            property string text: ""
            property bool dim: false
            property real big: 1
            property color tint: dim ? S.sub : S.text
            signal clicked(var mouse)
            signal wheel(real d)
            readonly property bool hovered: ma.containsMouse
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            height: S.barH - 10; radius: height / 2
            width: r.implicitWidth + 22 * S.k
            color: ma.containsMouse ? S.cardHi : "transparent"
            Behavior on color { ColorAnimation { duration: S.fast } }
            Row {
                id: r; anchors.centerIn: parent; spacing: 7 * S.k
                Ic { visible: it.icon !== ""; text: it.icon; font.pixelSize: Math.round(it.big * 18 * S.k); color: it.tint; anchors.verticalCenter: parent.verticalCenter }
                T { visible: it.text !== ""; text: it.text; font.pixelSize: Math.round(14 * S.k); font.features: ({ "tnum": 1 }); font.weight: Font.DemiBold; color: it.tint; anchors.verticalCenter: parent.verticalCenter }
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
            x: 10; height: parent.height; spacing: 8
            Island {
                Item1 {
                    icon: "󰣇"; big: 1.15; tint: S.accent
                    onClicked: m => {
                        if (m.button === Qt.LeftButton) Sh.toggle("dash")
                        else if (m.button === Qt.MiddleButton) Sh.powerModes(10)
                        else Sh.archMenu(10)
                    }
                }
                Repeater {
                    model: SystemTray.items
                    Item {
                        id: ti
                        required property var modelData
                        width: 32 * S.k; height: S.barH
                        Image {
                            anchors.centerIn: parent; width: Math.round(20 * S.k); height: width
                            source: ti.modelData.icon; sourceSize: Qt.size(48, 48); asynchronous: true
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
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
                Item1 {        // згорнуті вікна (Win+H)
                    readonly property var ws: Hyprland.workspaces.values.find(w => w.name === "special:minimized") || null
                    readonly property var wins: ws ? ws.toplevels.values : []
                    visible: wins.length > 0
                    icon: "󰖰"; text: String(wins.length)
                    onClicked: m => {
                        if (m.button === Qt.LeftButton && wins.length === 1) { Sh.tool(["minimize", "restore"]); return }
                        Sh.menu("min", "Згорнуті вікна", wins.map(w => ({ icon: "󰖯", text: w.title, act: () => Sh.tool(["minimize", "restore", w.address]) })),
                                mapToItem(null, 0, 0).x)
                    }
                }
            }
            Island {
                id: media
                readonly property var pl: Mpris.players.values.find(p => p.isPlaying) || null
                Item {        // хвилька звуку — лише коли щось грає
                    visible: width > 1; clip: true
                    width: Stat.waveOn && Stat.wave.length ? 14 * 5 * S.k + 14 : 0; height: S.barH
                    Behavior on width { NumberAnimation { duration: S.mid; easing.type: Easing.OutQuint } }
                    Row {
                        x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 2 * S.k; height: S.barH * 0.5
                        Repeater { model: 14
                            Rectangle { required property int index
                                width: 3 * S.k; radius: width / 2; anchors.verticalCenter: parent.verticalCenter; color: S.accent
                                height: Math.max(width, parent.height * (Stat.wave[index] || 0) / 100) } }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Sh.popup("audio") }
                }
                Item1 {
                    icon: Stat.volIcon; text: Math.round(Stat.vol * 100) + "%"; dim: Stat.muted
                    onClicked: m => m.button === Qt.LeftButton ? Sh.popup("audio") : m.button === Qt.MiddleButton ? Stat.muteMic() : Stat.mute()
                    onWheel: d => Stat.setVol(Stat.vol + d * 0.05)
                }
                Item1 {
                    icon: Stat.micMuted ? "󰍭" : "󰍬"; text: Math.round(Stat.micVol * 100) + "%"; dim: Stat.micMuted
                    onClicked: m => m.button === Qt.LeftButton ? Sh.popup("audio") : Stat.muteMic()
                    onWheel: d => Stat.setMic(Stat.micVol + d * 0.05)
                }
                Item1 {
                    visible: media.pl !== null
                    text: media.pl ? String(media.pl.trackTitle || media.pl.identity || "").replace(/^\(\d+\)\s*/, "").slice(0, 28) : ""
                    tint: S.sub
                    onClicked: m => { if (!media.pl) return; if (m.button === Qt.LeftButton) media.pl.togglePlaying(); else if (m.button === Qt.RightButton) media.pl.next(); else media.pl.previous() }
                }
            }
        }

        // ═════════ робочі столи ═════════
        Island {
            id: mid
            anchors.horizontalCenter: parent.horizontalCenter
            Item {
                id: wsBox
                readonly property var mon: Hyprland.monitors.values.find(m => m.name === bar.modelData.name) || null
                readonly property int cur: mon && mon.activeWorkspace ? mon.activeWorkspace.id : 0
                readonly property int count: {        // 1–4 завжди, далі — скільки зайнято
                    let n = Math.max(4, cur)
                    for (const w of Hyprland.workspaces.values) if (w.id > n && w.id <= 10 && w.toplevels.values.length) n = w.id
                    return Math.min(10, n)
                }
                readonly property real cell: Math.round(38 * S.k)
                width: count * cell; height: S.barH
                Behavior on width { NumberAnimation { duration: S.mid; easing.type: Easing.OutQuint } }
                Rectangle {        // підсвітка плавно переїжджає до активного столу
                    visible: wsBox.cur >= 1 && wsBox.cur <= 10
                    anchors.verticalCenter: parent.verticalCenter
                    x: (wsBox.cur - 1) * wsBox.cell + 1; width: wsBox.cell - 2; height: S.barH - 10; radius: height / 2; color: S.accent
                    Behavior on x { NumberAnimation { duration: 340; easing.type: Easing.OutQuint } }
                }
                Repeater {
                    model: wsBox.count
                    Item {
                        id: wsi
                        required property int index
                        readonly property var ws: Hyprland.workspaces.values.find(w => w.id === index + 1) || null
                        readonly property bool act: wsBox.cur === index + 1
                        readonly property bool busy: !!ws && ws.toplevels.values.length > 0
                        x: index * wsBox.cell; width: wsBox.cell; height: S.barH
                        Rectangle { visible: wm.containsMouse && !wsi.act; anchors.centerIn: parent; width: parent.width - 2; height: S.barH - 10; radius: height / 2; color: S.cardHi }
                        T {
                            anchors.centerIn: parent; text: String(wsi.index + 1); font.pixelSize: Math.round(15 * S.k); font.weight: wsi.act || wsi.busy ? Font.Bold : Font.Medium
                            color: wsi.act ? S.onAccent : wsi.ws && wsi.ws.urgent ? S.warn : wsi.busy ? S.text : S.sub
                            Behavior on color { ColorAnimation { duration: 200 } }
                        }
                        Rectangle { visible: wsi.busy && !wsi.act; anchors.horizontalCenter: parent.horizontalCenter; y: S.barH - 9 * S.k; width: 4; height: 4; radius: 2; color: S.accent }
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
            anchors.right: parent.right; anchors.rightMargin: 10
            height: parent.height; spacing: 8
            Island {
                id: sysI
                HoverHandler { id: hw }
                readonly property bool wide: hw.hovered
                onWideChanged: Stat.watchers += wide ? 1 : -1
                Component.onDestruction: if (wide) Stat.watchers -= 1
                Item1 { visible: sysI.wide; icon: "󰻠"; text: Stat.cpu + "%"; onClicked: Sh.popup("sys") }
                Item1 { visible: sysI.wide; icon: "󰍛"; text: Stat.ram + "%"; onClicked: Sh.popup("sys") }
                Item1 { visible: sysI.wide; icon: "󰔏"; text: Stat.temp + "°"; tint: Stat.temp > 88 ? S.warn : S.text; onClicked: Sh.popup("sys") }
                Item1 {
                    visible: Stat.hasBat
                    icon: Stat.batIcon; text: Stat.pct + "%"
                    tint: Stat.pct <= 15 && !Stat.ac ? S.warn : S.text
                    onClicked: m => m.button === Qt.LeftButton ? Sh.popup("sys") : Sh.powerModes(bar.width - 330)
                }
                Item1 { visible: !Stat.hasBat; icon: "󰓅"; onClicked: Sh.popup("sys") }
            }
            Island {
                Item1 { icon: "󰅌"; onClicked: Sh.clipboard() }
                Item1 { visible: Sh.usb; icon: "󱊞"; onClicked: Sh.popup("dev") }
                Item1 { icon: Stat.netIcon; dim: !Stat.online; onClicked: m => m.button === Qt.LeftButton ? Sh.popup("net") : Sh.settings(13, "") }
                Item1 { icon: Stat.btIcon; dim: !Stat.btOn; onClicked: m => m.button === Qt.LeftButton ? Sh.popup("bt") : (Stat.bt ? Stat.bt.enabled = !Stat.bt.enabled : 0) }
            }
            Island {
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    height: S.barH - 10; radius: height / 2; width: clkR.implicitWidth + 24 * S.k
                    color: cm.containsMouse ? S.cardHi : "transparent"
                    Behavior on color { ColorAnimation { duration: S.fast } }
                    SystemClock { id: clk; precision: S.user["time.clock"] === "hms" ? SystemClock.Seconds : SystemClock.Minutes }
                    Row {
                        id: clkR; anchors.centerIn: parent; spacing: 7 * S.k
                        Ic { text: "󰥔"; font.pixelSize: Math.round(17 * S.k); color: S.accent; anchors.verticalCenter: parent.verticalCenter }
                        Digits {
                            anchors.verticalCenter: parent.verticalCenter
                            text: S.user["time.clock"] === "date" ? ["нд", "пн", "вт", "ср", "чт", "пт", "сб"][clk.date.getDay()] + " " + Qt.formatDateTime(clk.date, "dd.MM  HH:mm")
                                : Qt.formatDateTime(clk.date, S.user["time.clock"] === "hms" ? "HH:mm:ss" : "HH:mm")
                            size: Math.round(19 * S.k)
                        }
                    }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Sh.popup("cal") }
                }
            }
            Island {
                Item1 { text: Stat.lang; onClicked: Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]) }
                Item1 {
                    icon: Sh.dnd ? "󰂛" : "󰂚"; dim: Sh.dnd
                    onClicked: m => { if (m.button === Qt.LeftButton) Sh.toggle("notifs"); else Sh.dnd = !Sh.dnd }
                    Rectangle { visible: Sh.unread > 0; width: 8; height: 8; radius: 4; color: S.warn; x: parent.width - 15 * S.k; y: 5 * S.k }
                }
            }
        }
        TrayMenu { id: trayMenu; win: bar }
    }
}
