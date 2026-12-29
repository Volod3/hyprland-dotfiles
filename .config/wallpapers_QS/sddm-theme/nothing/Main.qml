import QtQuick
import QtQuick.Effects

// ═══════════════════════════════════════════════════════════════════
//  SDDM «Nothing» — екран входу в стилі nshell. Кольори й фон — з поточної теми (theme.conf.user, пише tools/theme).
//  Перевірка:  sddm-greeter-qt6 --test-mode --theme ~/.config/wallpapers_QS/sddm-theme/nothing
// ═══════════════════════════════════════════════════════════════════
Rectangle {
    id: root
    width: 1920; height: 1080
    readonly property color cBg: config.bg || "#000000"
    readonly property color cText: config.text || "#f4f4f4"
    readonly property color cSub: config.sub || "#8e8e8e"
    readonly property color cAccent: config.accent || "#f4f4f4"
    readonly property color cOn: config.onAccent || "#000000"
    readonly property color cWarn: config.warn || "#ff5a5f"
    readonly property color cRed: config.signal || "#d71921"
    readonly property color cLine: Qt.tint(cBg, Qt.rgba(1, 1, 1, 0.16))
    readonly property string icon: "JetBrainsMono Nerd Font"
    color: cBg
    FontLoader { id: fSans; source: "assets/Onest.ttf" }
    FontLoader { id: fDoto; source: "assets/Doto.ttf" }
    FontLoader { id: fHead; source: "assets/Handjet.ttf" }
    function al(c, k) { return Qt.rgba(c.r, c.g, c.b, k) }
    component Glass: ShaderEffect {          // «рідке скло» — той самий шейдер, що й у nshell
        property vector2d sz: Qt.vector2d(width, height)
        property real r: parent && parent.radius !== undefined ? parent.radius : 0
        property real hang: 0
        property color tint: "transparent"
        property color glow: "transparent"
        property real rim: 0.5
        property real lens: 5
        anchors.fill: parent
        blending: true
        fragmentShader: "assets/glass.frag.qsb"
    }

    property int userIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    Repeater { id: usersRep; model: userModel; Item { required property string name; required property string realName } }
    Repeater { id: sessRep; model: sessionModel; Item { required property string name }
        onItemAdded: (i, it) => { if (sessionModel.lastIndex < 0 && String(it.name).toLowerCase() === "hyprland") root.sessionIndex = i } }
    readonly property var curUser: usersRep.count > userIndex ? usersRep.itemAt(userIndex) : null
    readonly property string userName: curUser ? curUser.name : userModel.lastUser || ""
    readonly property string sessionName: sessRep.count > sessionIndex && sessRep.itemAt(sessionIndex) ? sessRep.itemAt(sessionIndex).name : ""
    property bool busy: false
    property string msg: ""
    property string confirm: ""

    function login() { if (busy) return; busy = true; msg = ""; sddm.login(userName, field.text, sessionIndex) }
    Connections {
        target: sddm
        function onLoginFailed() { root.busy = false; root.msg = "Неправильний пароль"; field.text = ""; shake.restart(); field.forceActiveFocus() }
        function onLoginSucceeded() { leave.start() }
    }
    Timer { interval: 150; repeat: true; running: true; property int n: 0; onTriggered: { field.forceActiveFocus(); if (++n >= 10) stop() } }
    Timer { id: confirmReset; interval: 3500; onTriggered: root.confirm = "" }

    Image { id: wp; anchors.fill: parent; source: config.background || "assets/background.png"; fillMode: Image.PreserveAspectCrop; sourceSize.width: 1920
            onStatusChanged: if (status === Image.Error && String(source).indexOf("assets/") < 0) source = "assets/background.png" }
    Rectangle { anchors.fill: parent; color: root.cBg; opacity: Number(config.dim || 0) }

    // ── годинник ──
    Column {
        x: 90; y: 70; spacing: -14
        property date now: new Date()
        id: clk
        Timer { interval: 1000; running: true; repeat: true; onTriggered: clk.now = new Date() }
        Row {
            Text { text: Qt.formatTime(clk.now, "HH"); color: root.cText; font.family: fDoto.name; font.pixelSize: 200; font.weight: Font.Black }
            Item { width: 62; height: 240; Repeater { model: 2; Rectangle { required property int index; x: 20; y: 100 + index * 58; width: 20; height: 20; radius: 5; color: root.cText } } }
            Text { text: Qt.formatTime(clk.now, "mm"); color: root.cText; font.family: fDoto.name; font.pixelSize: 200; font.weight: Font.Black }
            Rectangle { y: 60; width: 18; height: 18; radius: 9; color: root.cRed }
        }
        Text {
            x: 8; color: root.cText; font.family: fHead.name; font.variableAxes: ({ "ELSH": 2, "ELGR": 1 }); font.pixelSize: 38; font.weight: Font.Medium
            text: { const d = ["неділя", "понеділок", "вівторок", "середа", "четвер", "п’ятниця", "субота"]
                    const m = ["січня", "лютого", "березня", "квітня", "травня", "червня", "липня", "серпня", "вересня", "жовтня", "листопада", "грудня"]
                    return d[clk.now.getDay()] + ", " + clk.now.getDate() + " " + m[clk.now.getMonth()] }
        }
    }

    // ── вхід ──
    MultiEffect { id: wpBlur; anchors.fill: parent; source: wp; blurEnabled: true; blur: 1; blurMax: 64; blurMultiplier: 1.4; saturation: 0.25; visible: false; layer.enabled: true }
    Item {
        id: pane
        x: box.x - 30; y: box.y - 30; width: box.width + 60; height: box.height + 46
        ShaderEffectSource { id: piece; anchors.fill: parent; sourceItem: wpBlur; sourceRect: Qt.rect(pane.x, pane.y, pane.width, pane.height); visible: false }
        Rectangle { id: paneM; anchors.fill: parent; radius: 40; visible: false; layer.enabled: true }
        MultiEffect { anchors.fill: parent; source: piece; maskEnabled: true; maskSource: paneM; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
        Glass { tint: root.al(root.cBg, 0.42); r: 40; rim: 0.7; lens: 12; glow: root.al(root.cAccent, 0.25) }
    }
    Column {
        id: box
        property real sx: 0
        anchors.horizontalCenter: parent.horizontalCenter; anchors.horizontalCenterOffset: sx
        y: parent.height * 0.56; spacing: 16; width: 380
        SequentialAnimation {
            id: shake
            NumberAnimation { target: box; property: "sx"; to: -14; duration: 50 }
            NumberAnimation { target: box; property: "sx"; to: 12; duration: 60 }
            NumberAnimation { target: box; property: "sx"; to: -7; duration: 60 }
            NumberAnimation { target: box; property: "sx"; to: 0; duration: 70 }
        }
        Item {
            anchors.horizontalCenter: parent.horizontalCenter; width: 88; height: 88
            Image { id: av; anchors.fill: parent; source: "assets/avatar.png"; visible: false }
            Rectangle { id: avM; anchors.fill: parent; radius: 44; visible: false; layer.enabled: true }
            MultiEffect { anchors.fill: parent; source: av; maskEnabled: true; maskSource: avM }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.curUser && root.curUser.realName ? root.curUser.realName : root.userName
            color: root.cText; font.family: fSans.name; font.pixelSize: 20; font.weight: Font.DemiBold
            MouseArea { anchors.fill: parent; enabled: userModel.count > 1; cursorShape: Qt.PointingHandCursor; onClicked: root.userIndex = (root.userIndex + 1) % userModel.count }
        }
        Rectangle {
            width: parent.width; height: 58; radius: 29; color: root.al(root.cText, 0.09)
            border.width: root.msg ? 1 : 0; border.color: root.cWarn
            Glass { rim: 0.5; lens: 7 }
            TextInput {
                id: field
                anchors.fill: parent; anchors.leftMargin: 24; anchors.rightMargin: 66
                verticalAlignment: TextInput.AlignVCenter; echoMode: TextInput.Password; passwordCharacter: "●"; clip: true; focus: true
                color: root.cText; font.family: fSans.name; font.pixelSize: 18; enabled: !root.busy
                selectionColor: root.cAccent; selectedTextColor: root.cOn
                onAccepted: root.login()
                onTextChanged: if (text.length) root.msg = ""
                Keys.onEscapePressed: text = ""
                // цифровий блок вводить цифри завжди, навіть без Num Lock
                Keys.onPressed: e => {
                    if (!(e.modifiers & Qt.KeypadModifier) || e.text.length) return
                    const m = ({ [Qt.Key_Insert]: "0", [Qt.Key_End]: "1", [Qt.Key_Down]: "2", [Qt.Key_PageDown]: "3", [Qt.Key_Left]: "4", [Qt.Key_Clear]: "5",
                                 [Qt.Key_Right]: "6", [Qt.Key_Home]: "7", [Qt.Key_Up]: "8", [Qt.Key_PageUp]: "9", [Qt.Key_Delete]: "." })[e.key]
                    if (m !== undefined) { field.insert(field.cursorPosition, m); e.accepted = true }
                }
                Text { visible: !field.text; height: parent.height; verticalAlignment: Text.AlignVCenter; text: root.busy ? "Входжу…" : "Пароль"; color: root.cSub; font: field.font }
            }
            Rectangle {
                anchors.right: parent.right; anchors.rightMargin: 7; anchors.verticalCenter: parent.verticalCenter
                width: 44; height: 44; radius: 22; color: root.cAccent; opacity: field.text ? 1 : 0.35
                Behavior on opacity { NumberAnimation { duration: 200 } }
                Glass { rim: 0.5; lens: 5 }
                Text { anchors.centerIn: parent; text: root.busy ? "󰔟" : "󰁔"; font.family: root.icon; font.pixelSize: 19; color: root.cOn }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.login() }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter; height: 18
            text: root.msg || (keyboard.capsLock ? "Увімкнено Caps Lock" : "")
            color: root.cWarn; font.family: fSans.name; font.pixelSize: 13
        }
    }

    component Pill: Rectangle {
        id: pl
        property string ic: ""
        property string label: ""
        property bool hot: false
        signal clicked()
        height: 44; radius: 22; width: pr.implicitWidth + 32
        color: hot ? root.cRed : root.al(root.cBg, pm.containsMouse ? 0.35 : 0.55)
        Behavior on color { ColorAnimation { duration: 160 } }
        Glass { rim: 0.55; lens: 6 }
        Row { id: pr; anchors.centerIn: parent; spacing: 8
            Text { visible: pl.ic; text: pl.ic; font.family: root.icon; font.pixelSize: 17; color: pl.hot ? "#ffffff" : root.cText; anchors.verticalCenter: parent.verticalCenter }
            Text { visible: pl.label; text: pl.label; font.family: fSans.name; font.pixelSize: 13; font.weight: Font.Medium; color: pl.hot ? "#ffffff" : root.cText; anchors.verticalCenter: parent.verticalCenter } }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pl.clicked() }
    }
    Row {
        anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 32; spacing: 10
        Pill { ic: "󰍹"; label: root.sessionName; onClicked: root.sessionIndex = (root.sessionIndex + 1) % Math.max(1, sessRep.count) }
        Pill { visible: !!keyboard.layouts && keyboard.layouts.length > 0; ic: "󰌌"
               label: keyboard.layouts && keyboard.layouts.length ? String(keyboard.layouts[keyboard.currentLayout].shortName).toUpperCase() : ""
               onClicked: keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length }
    }
    Row {
        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 32; spacing: 10
        Pill { visible: sddm.canSuspend; ic: "󰤄"; onClicked: sddm.suspend() }
        Pill { visible: sddm.canReboot; ic: "󰜉"; hot: root.confirm === "r"; label: hot ? "Точно?" : ""; onClicked: { if (hot) sddm.reboot(); else { root.confirm = "r"; confirmReset.restart() } } }
        Pill { visible: sddm.canPowerOff; ic: "󰐥"; hot: root.confirm === "p"; label: hot ? "Точно?" : ""; onClicked: { if (hot) sddm.powerOff(); else { root.confirm = "p"; confirmReset.restart() } } }
    }
    Rectangle { id: fade; anchors.fill: parent; color: "#000000"; opacity: 0; z: 10 }
    NumberAnimation { id: leave; target: fade; property: "opacity"; to: 1; duration: 260 }
}
