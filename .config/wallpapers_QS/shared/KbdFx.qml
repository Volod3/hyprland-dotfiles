import QtQuick

// Ефекти й колір підсвітки клавіатури (лише якщо ноутбук уміє — asus-wmi). Самі кнопки — у кольорах теми, а не клавіатури;
// палітра згорнута в рядок «Колір» і розкривається кліком (expanded — показана одразу, у «Налаштуваннях»).
Column {
    id: fx
    required property var kb                    // KbdLight
    property color cAccent: "#8cc8ff"
    property color cText: "#e8ecf4"
    property color cSub: "#8f98ab"
    property color cTrack: Qt.rgba(1, 1, 1, 0.08)
    property string font: ""
    property string iconFont: "JetBrainsMono Nerd Font"
    property var px: n => n
    property bool expanded: false
    property bool open: expanded
    spacing: 10
    visible: kb.rgb

    Rectangle {                                 // ефект: підсвітка вибраного переїжджає
        width: parent.width; height: 50; radius: 16
        color: fx.cTrack
        Rectangle {
            y: 3; height: parent.height - 6; width: (parent.width - 6) / 4; radius: 13
            x: 3 + width * fx.kb.mode
            Behavior on x { NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
            color: Qt.rgba(fx.cAccent.r, fx.cAccent.g, fx.cAccent.b, 0.20)
            border.width: 1; border.color: Qt.rgba(fx.cAccent.r, fx.cAccent.g, fx.cAccent.b, 0.50)
        }
        Row {
            x: 3; width: parent.width - 6; height: parent.height
            Repeater {
                model: [ { m: 0, i: "󰝤", t: "Статично" }, { m: 1, i: "󰞍", t: "Дихання" }, { m: 2, i: "󰏘", t: "Веселка" }, { m: 3, i: "󱐋", t: "Пульс" } ]
                Item {
                    id: ef
                    required property var modelData
                    readonly property bool on: fx.kb.mode === modelData.m
                    width: parent.width / 4; height: parent.height
                    scale: em.pressed ? 0.93 : 1
                    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                    Column {
                        anchors.centerIn: parent
                        spacing: 2
                        Glyph { anchors.horizontalCenter: parent.horizontalCenter; area: ef; text: ef.modelData.i; font.family: fx.iconFont; font.pixelSize: 15
                                color: ef.on ? fx.cAccent : em.containsMouse ? fx.cText : fx.cSub; Behavior on color { ColorAnimation { duration: 220 } } }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: ef.modelData.t; font.pixelSize: fx.px(10); font.family: fx.font
                               color: ef.on || em.containsMouse ? fx.cText : fx.cSub; Behavior on color { ColorAnimation { duration: 220 } } }
                    }
                    MouseArea { id: em; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: fx.kb.setFx(ef.modelData.m, fx.kb.rgbColor) }
                }
            }
        }
    }

    Item {                                      // колір (у «Веселки» свої — рядок ховається)
        id: cl
        readonly property bool need: fx.kb.mode !== 2
        readonly property string mine: String(fx.cAccent).slice(-6)
        readonly property var names: ({ "8cc8ff": "блакитний", "f2b8d4": "рожевий", "b48cff": "фіолетовий", "7ee0b8": "м'ятний", "ffcf7a": "жовтий",
                                        "ff8a65": "помаранчевий", "ff5c7a": "червоний", "ffffff": "білий" })
        readonly property var list: [mine].concat(Object.keys(names).filter(c => !near(c, mine)))
        function near(a, b) { return [0, 2, 4].every(i => Math.abs(parseInt(a.slice(i, i + 2), 16) - parseInt(b.slice(i, i + 2), 16)) < 14) }
        readonly property int at: list.indexOf(fx.kb.rgbColor)
        width: parent.width; clip: true
        height: need ? 26 + (fx.open ? 42 : 0) : 0
        visible: height > 0.5
        opacity: need ? 1 : 0
        Behavior on height { NumberAnimation { duration: 340; easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: 220 } }
        Text { x: 4; height: 26; verticalAlignment: Text.AlignVCenter; text: "Колір"; color: fx.cText; font.pixelSize: fx.px(12); font.family: fx.font }
        Text { anchors.right: parent.right; anchors.rightMargin: fx.expanded ? 4 : 26; height: 26; verticalAlignment: Text.AlignVCenter
               text: cl.at === 0 ? "як у теми" : cl.names[fx.kb.rgbColor] || "свій"; color: fx.cSub; font.pixelSize: fx.px(11); font.family: fx.font }
        Glyph { visible: !fx.expanded; alive: false; anchors.right: parent.right; anchors.rightMargin: 4; y: (26 - height) / 2; text: "󰅀"; font.family: fx.iconFont; font.pixelSize: 14; color: hm.containsMouse ? fx.cText : fx.cSub
                rotation: fx.open ? 180 : 0; Behavior on rotation { NumberAnimation { duration: 340; easing.type: Easing.OutQuint } } }
        MouseArea { id: hm; enabled: !fx.expanded; width: parent.width; height: 26; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: fx.open = !fx.open }
        Item {
            id: dots
            y: 32; width: parent.width; height: 34
            opacity: fx.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 260 } }
            readonly property real step: Math.min(44, (width - 34) / Math.max(1, cl.list.length - 1))
            readonly property real x0: (width - step * (cl.list.length - 1)) / 2
            Rectangle {                         // кільце вибраного — переїжджає від кольору до кольору
                visible: cl.at >= 0
                width: 34; height: 34; radius: 17; x: dots.x0 + dots.step * Math.max(0, cl.at) - 17
                Behavior on x { NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
                color: "transparent"; border.width: 2; border.color: fx.cText; opacity: 0.7
            }
            Repeater {
                model: cl.list
                Rectangle {
                    id: dot
                    required property string modelData
                    required property int index
                    x: dots.x0 + dots.step * index - width / 2; anchors.verticalCenter: parent.verticalCenter
                    width: 22; height: 22; radius: 11; color: "#" + modelData
                    scale: cm.pressed ? 0.85 : cm.containsMouse && fx.kb.rgbColor !== modelData ? 1.14 : 1
                    Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
                    MouseArea { id: cm; enabled: fx.open; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: fx.kb.setFx(fx.kb.mode, dot.modelData) }
                }
            }
        }
    }
}
