import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Services.Mpris
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Верхня панель. Три острівці: лого · трей · музика | робочі столи | стан · годинник · сповіщення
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
            width: row.implicitWidth + 8
            color: S.bg
            border.width: 1; border.color: S.line
            clip: true
            Behavior on width { NumberAnimation { duration: S.mid; easing.type: Easing.OutCubic } }
            Row { id: row; x: 4; height: parent.height; spacing: 0 }
        }
        // елемент острівця: іконка + текст, клік / коліщатко
        component Item1: Rectangle {
            id: it
            property string icon: ""
            property string text: ""
            property bool dim: false
            property color tint: dim ? S.sub : S.text
            signal clicked(var mouse)
            signal wheel(real d)
            readonly property bool hovered: ma.containsMouse
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            height: S.barH - 8; radius: height / 2
            width: r.implicitWidth + 18
            color: ma.containsMouse ? S.cardHi : "transparent"
            Behavior on color { ColorAnimation { duration: S.fast } }
            Row {
                id: r; anchors.centerIn: parent; spacing: 6
                Ic { visible: it.icon !== ""; text: it.icon; font.pixelSize: 15; color: it.tint; anchors.verticalCenter: parent.verticalCenter }
                T { visible: it.text !== ""; text: it.text; font.pixelSize: 12; font.weight: Font.DemiBold; color: it.tint; anchors.verticalCenter: parent.verticalCenter }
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
            x: 10; height: parent.height; spacing: 6
            Island {
                Item1 {
                    icon: "󰣇"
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
                        width: 28; height: S.barH
                        Image {
                            anchors.centerIn: parent; width: 17; height: 17
                            source: ti.modelData.icon; sourceSize: Qt.size(34, 34); asynchronous: true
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
                visible: pl !== null
                Item1 {
                    icon: "󰎇"
                    text: media.pl ? String(media.pl.trackTitle || media.pl.identity || "").replace(/^\(\d+\)\s*/, "").slice(0, 34) : ""
                    onClicked: m => { if (m.button === Qt.LeftButton) Sh.popup("audio"); else if (media.pl) m.button === Qt.RightButton ? media.pl.next() : media.pl.togglePlaying() }
                    onWheel: d => Stat.setVol(Stat.vol + d * 0.05)
                }
            }
        }

        // ═════════ робочі столи ═════════
        Island {
            id: mid
            anchors.horizontalCenter: parent.horizontalCenter
            Repeater {
                model: 10
                Item {
                    id: wsi
                    required property int index
                    readonly property var ws: Hyprland.workspaces.values.find(w => w.id === index + 1) || null
                    readonly property bool act: !!ws && ws.active && ws.monitor && ws.monitor.name === bar.modelData.name
                    readonly property bool busy: !!ws && ws.toplevels.values.length > 0
                    height: S.barH; width: act ? 40 : 22
                    Behavior on width { NumberAnimation { duration: S.mid; easing.type: Easing.OutCubic } }
                    Rectangle {
                        anchors.centerIn: parent
                        height: wsi.act ? 20 : wsi.busy ? 8 : wm.containsMouse ? 8 : 4
                        width: wsi.act ? 34 : height
                        radius: height / 2
                        color: wsi.ws && wsi.ws.urgent ? S.red : wsi.act || wsi.busy ? S.accent : S.sub
                        opacity: wsi.act || wsi.busy || wm.containsMouse ? 1 : 0.55
                        Behavior on width { NumberAnimation { duration: S.mid; easing.type: Easing.OutCubic } }
                        Behavior on height { NumberAnimation { duration: S.mid; easing.type: Easing.OutCubic } }
                        Dot { anchors.centerIn: parent; visible: wsi.act; text: String(wsi.index + 1); color: S.onAccent; font.pixelSize: 17; font.weight: Font.Bold }
                    }
                    MouseArea {
                        id: wm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = " + (wsi.index + 1) + " })")
                        onWheel: w => Hyprland.dispatch("hl.dsp.focus({ workspace = \"e" + (w.angleDelta.y > 0 ? "-1" : "+1") + "\" })")
                    }
                }
            }
        }

        // ═════════ праворуч ═════════
        Row {
            id: right
            anchors.right: parent.right; anchors.rightMargin: 10
            height: parent.height; spacing: 6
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
                Item1 {
                    icon: Stat.volIcon; text: Math.round(Stat.vol * 100) + "%"; dim: Stat.muted
                    onClicked: m => m.button === Qt.LeftButton ? Sh.popup("audio") : m.button === Qt.MiddleButton ? Stat.muteMic() : Stat.mute()
                    onWheel: d => Stat.setVol(Stat.vol + d * 0.05)
                }
                Item1 { visible: Stat.micMuted; icon: "󰍭"; tint: S.warn; onClicked: Stat.muteMic() }
                Item1 { icon: Stat.netIcon; dim: !Stat.online; onClicked: m => m.button === Qt.LeftButton ? Sh.popup("net") : Sh.settings(13, "") }
                Item1 { icon: Stat.btIcon; dim: !Stat.btOn; onClicked: m => m.button === Qt.LeftButton ? Sh.popup("bt") : (Stat.bt ? Stat.bt.enabled = !Stat.bt.enabled : 0) }
                Item1 { icon: "󰅌"; onClicked: m => m.button === Qt.LeftButton ? Sh.clipboard() : Sh.settings(-1, "") }
                Item1 { visible: Sh.usb; icon: "󱊞"; onClicked: Sh.popup("dev") }
                Item1 { text: Stat.lang; onClicked: Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]) }
            }
            Island {
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    height: S.barH - 8; radius: height / 2; width: clkT.implicitWidth + 20
                    color: cm.containsMouse ? S.cardHi : "transparent"
                    SystemClock { id: clk; precision: S.user["time.clock"] === "hms" ? SystemClock.Seconds : SystemClock.Minutes }
                    Digits {
                        id: clkT; anchors.centerIn: parent
                        text: Qt.formatDateTime(clk.date, S.user["time.clock"] === "hms" ? "HH:mm:ss" : S.user["time.clock"] === "date" ? "dd.MM HH:mm" : "HH:mm")
                        size: 19
                    }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Sh.popup("cal") }
                }
                Item1 {
                    icon: Sh.dnd ? "󰂛" : "󰂚"; dim: Sh.dnd
                    onClicked: m => { if (m.button === Qt.LeftButton) Sh.toggle("notifs"); else Sh.dnd = !Sh.dnd }
                    Rectangle { visible: Sh.unread > 0; width: 7; height: 7; radius: 3.5; color: S.red; x: parent.width - 13; y: 4 }
                }
            }
        }
        TrayMenu { id: trayMenu; win: bar }
    }
}
