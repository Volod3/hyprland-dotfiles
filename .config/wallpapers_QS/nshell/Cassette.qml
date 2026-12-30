import Quickshell
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Shapes

// Тема «Синтвейв»: касета на столі. Грає музика — котушки крутяться, плівка перемотується з лівої на праву, на наклейці — пісня.
// Клік — пауза / далі · коліщатко — гучність · краї касети — попередня й наступна · утримати — перевернути касету.
Scope {
    id: cs
    readonly property var pl: Stat.player
    readonly property bool play: !!pl && pl.isPlaying || !pl && Stat.sounding
    property real pos: 0.35
    property bool flip: false
    Timer { interval: 1000; repeat: true; running: cs.play && win.live; triggeredOnStart: true; onTriggered: { const p = cs.pl; if (p && p.length > 0) { p.positionChanged(); cs.pos = Math.max(0, Math.min(1, p.position / p.length)) } else cs.pos = (cs.pos + 1 / 1800) % 1 } }
    Connections { target: Sh; function onFx(ev) { if (ev === "usb-in" || ev === "theme" || ev === "unlock") insert.restart(); if (ev === "error" || ev === "critical") glitch.restart() } }
    Toy {
        id: win; key: "toy-cassette"; w: 316; h: 226
        Item {
            id: body; width: 300; height: 190; x: 8; y: 6
            property real drop: 0
            property real gl: 0
            property real turn: cs.flip ? 180 : 0
            Behavior on turn { NumberAnimation { duration: 700; easing.type: Easing.InOutCubic } }
            readonly property bool back: turn > 90
            transform: [Rotation { origin.x: 150; origin.y: 95; axis { x: 0; y: 1; z: 0 } angle: body.turn }, Translate { y: body.drop; x: body.gl * 6 * Math.sin(body.gl * 40) }]
            NumberAnimation { id: glitch; target: body; property: "gl"; from: 1; to: 0; duration: 700 }
            SequentialAnimation { id: insert
                NumberAnimation { target: body; property: "drop"; to: -46; duration: 260; easing.type: Easing.OutCubic }
                NumberAnimation { target: body; property: "drop"; to: 0; duration: 520; easing.type: Easing.OutBounce } }
            scale: ma.pressed ? 0.975 : 1; Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
            Rectangle { anchors.fill: parent; radius: 13; border.width: 1.5; border.color: "#7a4f8c"
                        gradient: Gradient { GradientStop { position: 0; color: "#33204a" } GradientStop { position: 0.5; color: "#221433" } GradientStop { position: 1; color: "#160c24" } } }
            Repeater { model: 4; Rectangle { required property int index; width: 8; height: 8; radius: 4; x: index % 2 ? 284 : 8; y: index < 2 ? 8 : 174; color: "#0d0716"; border.width: 1; border.color: "#6a4680"; Rectangle { anchors.centerIn: parent; width: 5; height: 1; rotation: 35 + parent.index * 50; color: "#8a63a3" } } }
            // наклейка
            Rectangle {
                x: 20; y: 14; width: 260; height: 122; radius: 7; clip: true; color: "#fff1dc"
                Repeater { model: 5; Rectangle { required property int index; y: 76 + index * 9.4; width: 260; height: 10; color: ["#ffd166", "#ffb35c", "#ff8a6b", "#ff5fa2", "#a34bd6"][index] } }
                Rectangle { width: 24; height: 24; x: 8; y: 7; radius: 3; color: "#2a1838"; Text { anchors.centerIn: parent; text: cs.flip ? "B" : "A"; color: "#fff1dc"; font.family: S.sans; font.weight: Font.Black; font.pixelSize: 16
                            transform: Scale { origin.x: 6; xScale: body.back ? -1 : 1 } } }
                Item { x: 40; y: 5; width: 212; height: 30; transform: Scale { origin.x: 106; xScale: body.back ? -1 : 1 }
                    T { width: 212; y: 0; text: cs.pl && cs.pl.trackTitle ? cs.pl.trackTitle : cs.play ? Tr.t("Ефір") : Tr.t("Мікстейп ’84"); color: "#2a1838"; font.pixelSize: 14; font.weight: Font.Bold }
                    T { width: 212; y: 17; text: cs.pl && cs.pl.trackArtist ? cs.pl.trackArtist : cs.play ? Tr.t("грає звук") : Tr.t("увімкни музику"); color: "#8a5a78"; font.pixelSize: 11 } }
                Rectangle { x: 8; y: 36; width: 244; height: 1; color: "#40a34bd6" }
            }
            // віконце з котушками
            Rectangle {
                x: 62; y: 54; width: 176; height: 58; radius: 29; color: "#180d24"; border.width: 2; border.color: "#f7e3ff"
                component Reel: Item {
                    property real amt: 0.5
                    width: 58; height: 58; anchors.verticalCenter: parent.verticalCenter
                    Rectangle { anchors.centerIn: parent; width: 30 + 25 * Math.sqrt(parent.amt); height: width; radius: width / 2; color: "#4a2b22"; border.width: 1; border.color: "#6b4334"; Behavior on width { NumberAnimation { duration: 900 } } }
                    Item { id: hub; anchors.centerIn: parent; width: 26; height: 26
                        Rectangle { anchors.fill: parent; radius: 13; color: "#fdf6ff" } Rectangle { anchors.centerIn: parent; width: 13; height: 13; radius: 6.5; color: "#180d24" }
                        Repeater { model: 6; Rectangle { required property int index; x: 11.5; y: 3.5; width: 3; height: 6; color: "#180d24"; transform: Rotation { origin.x: 1.5; origin.y: 9.5; angle: parent.index * 60 } property int i: index } }
                        RotationAnimator { target: hub; from: 0; to: 360; duration: 2600; loops: Animation.Infinite; running: cs.play && win.live } }
                }
                Rectangle { x: 60; y: 14; width: 56; height: 30; radius: 3; color: "#2b1a3e"; clip: true; Rectangle { height: 30; width: 56 * cs.pos; color: "#ff5fa2"; opacity: 0.35 } }
                Reel { x: 1; amt: 1 - cs.pos } Reel { x: 117; amt: cs.pos }
            }
            Shape { anchors.fill: parent; ShapePath { strokeWidth: 1.5; strokeColor: "#7a4f8c"; fillColor: "#1b1029"; PathPolyline { path: [Qt.point(62, 189), Qt.point(76, 146), Qt.point(224, 146), Qt.point(238, 189)] } } }
            Repeater { model: [92, 122, 172, 202]; Rectangle { required property int modelData; x: modelData; y: 166; width: 9; height: 9; radius: 4.5; color: "#0a0511"; border.width: 1; border.color: "#5c3c70" } }
            // індикатор рівня на нижньому краї
            Row { anchors.horizontalCenter: parent.horizontalCenter; y: 151; spacing: 3; Repeater { model: 14; Rectangle { required property int index; readonly property real v: (Stat.wave[index] || 0) / 100; width: 6; height: 7; radius: 1.5; color: index > 11 ? "#ff5fa2" : index > 8 ? "#ffb35c" : "#2fd2ff"; opacity: 0.18 + 0.82 * Math.min(1, v * 1.4) } } }
            Glass { r: 13; rim: 0.7; lens: 6; style: 0 }
            MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; pressAndHoldInterval: 420
                onPressAndHold: { cs.flip = !cs.flip; Sh.tool(["sfx", "toy2"]) }
                onClicked: m => { const p = cs.pl; Sh.tool(["sfx", "toy"]); if (!p) { Quickshell.execDetached(["sh", "-c", "command -v spotify >/dev/null && exec spotify"]); return }
                                  if (m.x < 44 && p.canGoPrevious) p.previous(); else if (m.x > 256 && p.canGoNext) p.next(); else if (p.canTogglePlaying) p.togglePlaying() }
                onWheel: w => Stat.setVol(Stat.vol + (w.angleDelta.y > 0 ? 0.05 : -0.05)) }
        }
        T { anchors.horizontalCenter: parent.horizontalCenter; y: 203; opacity: ma.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 220 } } style: Text.Outline; styleColor: "#90000000"; font.pixelSize: 11
            text: ma.mouseX < 44 ? Tr.t("󰒮  попередня") : ma.mouseX > 256 ? Tr.t("наступна  󰒭") : cs.play ? Tr.t("клік — пауза, утримай — перевернути") : Tr.t("клік — грати, утримай — перевернути") }
    }
}
