import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Бокова панель (Win / клік по лого): годинник, перемикачі, повзунки, музика, обрані програми.
//  Клік по кружечку плитки — перемкнути, по решті — відкрити вікно.
// ═══════════════════════════════════════════════════════════════════
Sheet {
    id: sheet
    name: "dash"; side: "left"; w: 410
    body: Component {
        Column {
            id: d
            spacing: 14
            Component.onCompleted: { Stat.watchers++; Stat.refreshBright(); stP.running = true }
            Component.onDestruction: Stat.watchers--
            property var st: ({})
            Process {
                id: stP
                command: ["sh", "-c", "\"$1\"/gamemode status; pgrep -xf \"qs -p $HOME/.config/wallpapers_QS/bg_pet/shell.qml\" >/dev/null && [ ! -e ~/.cache/pet-hidden ] && echo on || echo off; pgrep -x tailscaled >/dev/null && echo on || echo off", "sh", S.tools]
                stdout: StdioCollector { onStreamFinished: { const l = text.trim().split("\n"); d.st = { game: l[0] === "on", pet: l[1] === "on", ts: l[2] === "on" } } }
            }
            Timer { id: again; interval: 900; onTriggered: stP.running = true }

            // ── годинник ──
            Item {
                width: parent.width; height: 92
                SystemClock { id: clk; precision: SystemClock.Minutes }
                Digits { id: big; text: Qt.formatTime(clk.date, "HH:mm"); size: 76; y: -14 }
                Rectangle { visible: S.digits === "Doto"; x: big.width + 6; y: 12; width: 9; height: 9; radius: 5; color: S.red }
                Dot {
                    y: 68; font.pixelSize: S.hpx(19); color: S.sub
                    text: { const n = ["неділя", "понеділок", "вівторок", "середа", "четвер", "п’ятниця", "субота"]
                            const m = ["січня", "лютого", "березня", "квітня", "травня", "червня", "липня", "серпня", "вересня", "жовтня", "листопада", "грудня"]
                            return n[clk.date.getDay()] + ", " + clk.date.getDate() + " " + m[clk.date.getMonth()] }
                }
                Column {
                    anchors.right: parent.right; y: 4; spacing: 6
                    Repeater {
                        model: [["CPU", Stat.cpu + "%"], ["RAM", Stat.ram + "%"], ["TEMP", Stat.temp + "°"]]
                        Row {
                            required property var modelData
                            anchors.right: parent.right; spacing: 8
                            Dot { text: modelData[0]; color: S.sub; font.pixelSize: S.hpx(16) }
                            Dot { text: modelData[1]; font.pixelSize: S.hpx(16); width: 46; horizontalAlignment: Text.AlignRight }
                        }
                    }
                }
            }

            // ── плитки ──
            Grid {
                id: grid
                columns: 2; spacing: 8
                component Tile: Rectangle {
                    id: t
                    property string icon; property string title; property string sub
                    property bool on: false
                    signal toggled()
                    signal opened()
                    width: (grid.width - 8) / 2; height: 60; radius: 30
                    color: tm.containsMouse ? S.cardHi : S.card
                    Behavior on color { ColorAnimation { duration: S.fast } }
                    Glass { rim: 0.38; lens: 7 }
                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: t.opened() }
                    Round { x: 8; anchors.verticalCenter: parent.verticalCenter; size: 44; icon: t.icon; on: t.on; color: t.on ? S.accent : S.cardHi; onClicked: t.toggled() }
                    Column {
                        x: 62; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 76; spacing: 1
                        T { width: parent.width; text: t.title; font.weight: Font.DemiBold }
                        T { width: parent.width; text: t.sub; color: S.sub; font.pixelSize: S.px(11) }
                    }
                }
                width: parent.width
                Tile { icon: Stat.netIcon; title: "Мережа"; sub: Stat.netName; on: Stat.online; onToggled: opened(); onOpened: { Sh.close(); Sh.popup("net") } }
                Tile { icon: Stat.btIcon; title: "Bluetooth"; sub: Stat.btDev ? Stat.btDev.name : Stat.btOn ? "Увімкнено" : "Вимкнено"; on: Stat.btOn
                       onToggled: if (Stat.bt) Stat.bt.enabled = !Stat.bt.enabled
                       onOpened: { Sh.close(); Sh.popup("bt") } }
                Tile { icon: "󰓅"; title: "Живлення"; sub: ({ performance: "Продуктивність", balanced: "Баланс", "power-saver": "Економія" })[Stat.profile]; on: Stat.profile !== "balanced"
                       onToggled: Sh.tool(["../bg_popups/popctl", "profile", ({ performance: "balanced", balanced: "power-saver", "power-saver": "performance" })[Stat.profile]])
                       onOpened: { Sh.close(); Sh.popup("sys") } }
                Tile { icon: Sh.dnd ? "󰂛" : "󰂚"; title: "Не турбувати"; sub: Sh.dnd ? "Увімкнено" : Sh.total ? Sh.total + " у центрі" : "Сповіщень немає"; on: Sh.dnd
                       onToggled: Sh.dnd = !Sh.dnd
                       onOpened: Sh.open("notifs") }
                Tile { icon: "󰖔"; title: "Нічне світло"; sub: S.user["night.enabled"] ? (S.user["night.schedule"] ? S.user["night.from"] + " – " + S.user["night.to"] : "Увімкнено") : "Вимкнено"; on: S.user["night.enabled"] === true
                       onToggled: Quickshell.execDetached([S.home + "/.config/quickshell-settings/bin/usettings", "set", "night.enabled", S.user["night.enabled"] ? "false" : "true"])
                       onOpened: { Sh.close(); Sh.settings(5, "Нічний") } }
                Tile { icon: "󰊴"; title: "Ігровий режим"; sub: d.st.game ? "Увімкнено" : "Автоматично"; on: d.st.game === true
                       onToggled: { Sh.tool(["gamemode", "toggle"]); again.restart() }
                       onOpened: { Sh.close(); Sh.settings(2, "") } }
            }

            // ── повзунки ──
            Column {
                width: parent.width; spacing: 6
                Ticks { width: parent.width; icon: Stat.volIcon; muted: Stat.muted; value: Stat.vol; onMoved: v => Stat.setVol(v); onIconClicked: Stat.mute() }
                Ticks { width: parent.width; icon: Stat.micMuted ? "󰍭" : "󰍬"; muted: Stat.micMuted; value: Stat.micVol; onMoved: v => Stat.setMic(v); onIconClicked: Stat.muteMic() }
                Ticks { width: parent.width; visible: Stat.blPath !== ""; icon: "󰃠"; value: Stat.bright; onMoved: v => Stat.setBright(v) }
            }

            // ── музика ──
            Rectangle {
                id: mu
                readonly property var pl: Mpris.players.values.find(p => p.isPlaying) || Mpris.players.values.find(p => p.trackTitle) || null
                visible: pl !== null
                width: parent.width; height: 76; radius: S.rCard; color: S.card
                Glass { rim: 0.38; lens: 7 }
                Rectangle { x: 10; y: 10; width: 56; height: 56; radius: 12; color: S.cardHi
                    Ic { anchors.centerIn: parent; text: "󰎇"; color: S.sub; font.pixelSize: 22 }
                    RoundImage { anchors.fill: parent; source: mu.pl ? mu.pl.trackArtUrl || "" : ""; radius: 12; maxSide: 128 } }
                Column {
                    x: 78; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 78 - 128; spacing: 2
                    T { width: parent.width; text: mu.pl ? String(mu.pl.trackTitle || mu.pl.identity).replace(/^\(\d+\)\s*/, "") : ""; font.weight: Font.DemiBold }
                    T { width: parent.width; text: mu.pl ? mu.pl.trackArtist || mu.pl.identity || "" : ""; color: S.sub; font.pixelSize: S.px(11) }
                }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    Round { size: 34; icon: "󰒮"; onClicked: mu.pl.previous() }
                    Round { size: 40; on: true; anchors.verticalCenter: parent.verticalCenter; icon: mu.pl && mu.pl.isPlaying ? "󰏤" : "󰐊"; onClicked: mu.pl.togglePlaying() }
                    Round { size: 34; icon: "󰒭"; onClicked: mu.pl.next() }
                }
            }

            // ── обране (зірочка в лаунчері) ──
            Row {
                visible: Apps.favs.length > 0
                spacing: 8
                Repeater {
                    model: Apps.favs.slice(0, 7)
                    Rectangle {
                        required property var modelData
                        width: (d.width - 48) / 7; height: width; radius: 16
                        color: fm.containsMouse ? S.cardHi : S.card
                        Glass { rim: 0.34; lens: 5 }
                        scale: fm.pressed ? 0.92 : fm.containsMouse ? 1.05 : 1
                        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                        Image { anchors.centerIn: parent; width: 28; height: 28; sourceSize: Qt.size(56, 56); source: Quickshell.iconPath(modelData.icon, "application-x-executable"); asynchronous: true }
                        MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Apps.launch(modelData) }
                    }
                }
            }

            // ── низ ──
            Item {
                width: parent.width; height: 40
                Row {
                    spacing: 8
                    Round { icon: "󰍉"; onClicked: Sh.open("launcher") }
                    Round { icon: "󰒓"; onClicked: { Sh.close(); Sh.settings(-1, "") } }
                    Round { icon: "󰏘"; onClicked: { Sh.close(); Sh.themes() } }
                    Round { icon: "󰄀"; onClicked: { Sh.close(); Sh.shot("region") } }
                    Round { icon: "󰄛"; on: d.st.pet === true
                            onClicked: { Sh.tool(["pet", "toggle"]); again.restart() } }
                }
                Row {
                    anchors.right: parent.right; spacing: 8
                    Round { icon: "󰌾"; onClicked: { Sh.close(); Sh.run("sleep 0.2; \"" + S.tools + "/lock\"") } }
                    Round { icon: "󰐥"; danger: true; onClicked: { Sh.close(); Sh.popup("power") } }
                }
            }
        }
    }
}
