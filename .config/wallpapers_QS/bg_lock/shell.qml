//@ pragma Env QSG_DISTANCEFIELD_ANTIALIASING=gray
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import QtQuick
import QtQuick.Effects

// ═══════════════════════════════════════════════════════════════════
//  Екран блокування (як у KDE): годинник, дата, аватар, поле пароля.
//  Заблокувати:  ~/.config/wallpapers_QS/tools/lock        (або Win+L / меню живлення / сон)
//  Перегляд без блокування (для налаштування вигляду):
//      LOCK_PREVIEW=1 qs -p ~/.config/wallpapers_QS/bg_lock/shell.qml      (Esc — закрити)
//  Пароль перевіряє PAM (той самий, що при вході). Після розблокування процес завершується.
// ═══════════════════════════════════════════════════════════════════
ShellRoot {
    id: root
    ThemeColors { id: tc }          // кольори поточної теми (Pause — меню тем)

    readonly property bool preview: Quickshell.env("LOCK_PREVIEW") === "1"
    readonly property string home: Quickshell.env("HOME")
    // шпалери поточної теми (tools/theme пише шлях у themes/current.json); запасний варіант — wp4
    readonly property string wallpaper: tc.preview.length ? "file://" + tc.preview : "file://" + home + "/.config/wallpapers_QS/bg_parallax_MDRG/assets/images/wp4.jpg"
    readonly property string avatar: "file://" + home + "/.config/wallpapers_QS/bg_parallax_MDRG/assets/gifs/mimi_spining.gif"
    readonly property string userName: Quickshell.env("USER") || home.split("/").pop()

    // шрифти — ті самі, що й у всьому інтерфейсі (Win+I → «Шрифти й панель»)
    FileView { id: uf; path: root.home + "/.config/hypr/user-settings.json"; blockLoading: true; printErrors: false }
    readonly property var ui: { try { return JSON.parse(uf.text()) } catch (e) { return ({}) } }
    readonly property string fSans: ui["ui.font"] || "Onest"
    readonly property string fHead: ui["ui.font_head"] === undefined ? "Handjet" : ui["ui.font_head"] || fSans
    readonly property string fClock: ui["ui.font_digits"] === undefined ? "Doto" : ui["ui.font_digits"] || fSans
    readonly property bool doto: fClock === "Doto"

    property string pw: ""
    property string msg: ""
    property bool busy: false
    property int fails: 0
    property bool leaving: false          // розблоковано — граємо анімацію виходу, тоді знімаємо блокування
    signal shake()

    function submit(t) {
        if (root.busy || !t.length) return
        root.pw = t
        root.busy = true
        root.msg = ""
        if (root.preview) { previewCheck.restart(); return }   // у перегляді пароль не перевіряється
        pam.start()
    }
    function unlockNow() {
        root.leaving = true
        leaveTimer.start()
    }
    // Відкрити KWallet тим самим паролем: після автовходу (SDDM без пароля) гаманець закритий, і Chrome
    // «вилогінювався». Помічник читає пароль і сам іде у фон — доробить, коли екран блокування вже закриється.
    // Пароль іде лише через канал (stdin), на диск і в аргументи не потрапляє. Відкритий гаманець — нічого не робить.
    Process {
        id: walletP
        property string secret: ""
        command: [Quickshell.env("HOME") + "/.config/wallpapers_QS/tools/kwallet-unlock"]
        stdinEnabled: true
        onStarted: { write(secret); secret = ""; stdinEnabled = false }
    }

    // розблокувати віддалено (SSH / Claude з телефона, якщо через VNC пароль не ввести):
    //   qs -p ~/.config/wallpapers_QS/bg_lock/shell.qml ipc call lock unlock
    // безпеки не зменшує: хто може виконати цю команду, той і так має доступ до сеансу
    IpcHandler {
        target: "lock"
        function unlock(): void { root.unlockNow() }
    }
    Timer {
        id: leaveTimer
        interval: 420
        onTriggered: { if (!root.preview) lock.locked = false; Qt.quit() }
    }

    PamContext {
        id: pam
        config: "swaylock"                 // /etc/pam.d/swaylock → auth include login
        user: root.userName
        onPamMessage: { if (pam.responseRequired) pam.respond(root.pw) }
        onCompleted: (result) => {
            root.busy = false
            if (result === PamResult.Success && !root.preview) { walletP.secret = root.pw; walletP.running = true }
            root.pw = ""
            if (result === PamResult.Success) { Quickshell.execDetached([Quickshell.env("HOME") + "/.config/wallpapers_QS/tools/sfx", "unlock"]); root.unlockNow(); return }
            Quickshell.execDetached([Quickshell.env("HOME") + "/.config/wallpapers_QS/tools/sfx", "error"])
            root.fails++
            root.msg = result === PamResult.MaxTries ? "Забагато спроб — зачекай трохи" : "Неправильний пароль"
            root.shake()
        }
        onError: (e) => { root.busy = false; root.pw = ""; root.msg = "Помилка перевірки пароля"; root.shake() }
    }
    Timer { id: previewCheck; interval: 600; onTriggered: { root.busy = false; root.msg = "Перегляд: пароль не перевіряється"; root.shake() } }

    // заряд батареї для рядка внизу
    property string battery: ""
    Process {
        running: true
        command: ["sh", "-c", "cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n1"]
        stdout: StdioCollector { onStreamFinished: root.battery = text.trim() }
    }
    SystemClock { id: clk; precision: SystemClock.Seconds }

    // ── сам вигляд (однаковий для блокування й перегляду) — як екран входу SDDM ──
    readonly property color cLine: Qt.tint(tc.bg, Qt.rgba(1, 1, 1, 0.16))
    component LockView: Item {
        id: v
        focus: true
        property real shownT: 0
        NumberAnimation on shownT { id: appear; running: false; from: 0; to: 1; duration: 380; easing.type: Easing.OutQuint }
        Component.onCompleted: { appear.start(); field.forceActiveFocus(); if (!root.preview) Quickshell.execDetached([Quickshell.env("HOME") + "/.config/wallpapers_QS/tools/sfx", "lock"]) }
        Timer { interval: 120; repeat: true; running: true; property int n: 0; onTriggered: { field.forceActiveFocus(); if (++n >= 8) stop() } }
        function kp(e) {
            if (!(e.modifiers & Qt.KeypadModifier) || e.text.length) return undefined
            return ({ [Qt.Key_Insert]: "0", [Qt.Key_End]: "1", [Qt.Key_Down]: "2", [Qt.Key_PageDown]: "3", [Qt.Key_Left]: "4", [Qt.Key_Clear]: "5",
                      [Qt.Key_Right]: "6", [Qt.Key_Home]: "7", [Qt.Key_Up]: "8", [Qt.Key_PageUp]: "9", [Qt.Key_Delete]: "." })[e.key]
        }
        // якщо фокус десь загубився — будь-яка клавіша все одно йде в поле
        Keys.onPressed: e => {
            if (field.activeFocus || root.busy) return
            field.forceActiveFocus()
            const k = v.kp(e)
            if (k !== undefined) { field.insert(field.cursorPosition, k); e.accepted = true }
            else if (e.text.length && [Qt.Key_Escape, Qt.Key_Return, Qt.Key_Enter].indexOf(e.key) < 0) { field.insert(field.cursorPosition, e.text); e.accepted = true }
        }
        Rectangle { anchors.fill: parent; color: tc.bg }
        Item {
            anchors.fill: parent
            opacity: root.leaving ? 0 : v.shownT
            Behavior on opacity { enabled: root.leaving; NumberAnimation { duration: 300; easing.type: Easing.InCubic } }
            Image { id: wp; anchors.fill: parent; source: root.wallpaper; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 1920 }
            Rectangle { anchors.fill: parent; color: tc.bg; opacity: tc.themeId === "nothing" ? 0 : 0.45 }
            Snowfall { anchors.fill: parent; active: tc.winter; amount: tc.snow * 0.8; drift: false }

            Column {
                x: 90; y: 70; spacing: root.doto ? -14 : -4
                Text {
                    visible: !root.doto
                    text: Qt.formatTime(clk.date, "HH:mm"); color: tc.text; font.family: root.fClock; font.features: ({ "tnum": 1 })
                    font.pixelSize: root.fClock === "Unbounded" ? 130 : 164; font.weight: Font.DemiBold; font.letterSpacing: -3
                }
                Row {
                    visible: root.doto
                    Text { text: Qt.formatTime(clk.date, "HH"); color: tc.text; font.family: "Doto"; font.pixelSize: 200; font.weight: Font.Black }
                    Item { width: 62; height: 240; Repeater { model: 2; Rectangle { required property int index; x: 20; y: 100 + index * 58; width: 20; height: 20; radius: 5; color: tc.text } } }
                    Text { text: Qt.formatTime(clk.date, "mm"); color: tc.text; font.family: "Doto"; font.pixelSize: 200; font.weight: Font.Black }
                    Rectangle { y: 60; width: 18; height: 18; radius: 9; color: tc.p.signal || "#d71921" }
                }
                Text {
                    x: 8; color: tc.text; font.family: root.fHead; font.variableAxes: root.fHead === "Handjet" ? ({ "ELSH": 2, "ELGR": 1 }) : ({}); font.pixelSize: root.fHead === "Handjet" ? 38 : 29; font.weight: Font.Medium
                    text: { const d = ["неділя", "понеділок", "вівторок", "середа", "четвер", "п’ятниця", "субота"]
                            const m = ["січня", "лютого", "березня", "квітня", "травня", "червня", "липня", "серпня", "вересня", "жовтня", "листопада", "грудня"]
                            return d[clk.date.getDay()] + ", " + clk.date.getDate() + " " + m[clk.date.getMonth()] }
                }
            }
            // скляна картка: розмиті шпалери під нею рахуються один раз (картинка не рухається)
            MultiEffect { id: wpBlur; anchors.fill: parent; source: wp; blurEnabled: true; blur: 1; blurMax: 64; blurMultiplier: 1.4; saturation: 0.25; visible: false; layer.enabled: true }
            Item {
                id: pane
                x: box.x - 30; y: box.y - 30; width: box.width + 60; height: box.height + 46
                ShaderEffectSource { id: piece; anchors.fill: parent; sourceItem: wpBlur; sourceRect: Qt.rect(pane.x, pane.y, pane.width, pane.height); visible: false }
                Rectangle { id: paneM; anchors.fill: parent; radius: 40; visible: false; layer.enabled: true }
                MultiEffect { anchors.fill: parent; source: piece; maskEnabled: true; maskSource: paneM; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
                Glass { tint: Qt.rgba(tc.bg.r, tc.bg.g, tc.bg.b, 0.42); r: 40; rim: 0.7; lens: 12; glow: Qt.rgba(tc.accent.r, tc.accent.g, tc.accent.b, 0.25) }
            }
            Column {
                id: box
                property real sx: 0
                anchors.horizontalCenter: parent.horizontalCenter; anchors.horizontalCenterOffset: sx
                y: parent.height * 0.56 + 16 * (1 - v.shownT); spacing: 16; width: 380
                SequentialAnimation {
                    id: shakeA
                    NumberAnimation { target: box; property: "sx"; to: -14; duration: 50 }
                    NumberAnimation { target: box; property: "sx"; to: 12; duration: 60 }
                    NumberAnimation { target: box; property: "sx"; to: -7; duration: 60 }
                    NumberAnimation { target: box; property: "sx"; to: 0; duration: 70 }
                }
                Connections { target: root; function onShake() { shakeA.restart(); field.text = ""; field.forceActiveFocus() } }
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter; width: 88; height: 88
                    Image { id: av; anchors.fill: parent; source: "file://" + root.home + "/.config/wallpapers_QS/shared/avatar.png"; visible: false }
                    Rectangle { id: avM; anchors.fill: parent; radius: 44; visible: false; layer.enabled: true }
                    MultiEffect { anchors.fill: parent; source: av; maskEnabled: true; maskSource: avM }
                }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.userName; color: tc.text; font.family: root.fSans; font.pixelSize: 20; font.weight: Font.DemiBold }
                Rectangle {
                    width: parent.width; height: 58; radius: 29; color: Qt.rgba(tc.text.r, tc.text.g, tc.text.b, 0.09)
                    border.width: root.msg.length && !root.busy ? 1 : 0; border.color: tc.warn
                    Glass { rim: 0.5; lens: 7 }
                    TextInput {
                        id: field
                        anchors.fill: parent; anchors.leftMargin: 24; anchors.rightMargin: 66
                        verticalAlignment: TextInput.AlignVCenter; echoMode: TextInput.Password; passwordCharacter: "●"; clip: true; focus: true
                        color: tc.text; font.family: root.fSans; font.pixelSize: 18; enabled: !root.busy
                        onAccepted: root.submit(text)
                        Keys.onEscapePressed: { if (root.preview) Qt.quit(); else text = "" }
                        Keys.onPressed: e => { const k = v.kp(e); if (k !== undefined) { field.insert(field.cursorPosition, k); e.accepted = true } }
                        Text { visible: !field.text.length; height: parent.height; verticalAlignment: Text.AlignVCenter; text: root.busy ? "Перевіряю…" : "Пароль"; color: tc.sub; font: field.font }
                    }
                    Rectangle {
                        anchors.right: parent.right; anchors.rightMargin: 7; anchors.verticalCenter: parent.verticalCenter
                        width: 44; height: 44; radius: 22; color: tc.accent; opacity: field.text.length ? 1 : 0.35
                        Behavior on opacity { NumberAnimation { duration: 200 } }
                        Glass { rim: 0.5; lens: 5 }
                        Text { anchors.centerIn: parent; text: root.busy ? "󰔟" : "󰁔"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 19; color: tc.onAccent }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.submit(field.text) }
                    }
                }
                Text { anchors.horizontalCenter: parent.horizontalCenter; height: 18; text: root.msg; color: tc.warn; font.family: root.fSans; font.pixelSize: 13 }
            }
            Text { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 36
                   text: (root.preview ? "Esc — закрити    " : "") + (root.battery.length ? "󰁹  " + root.battery + "%" : ""); color: tc.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 15 }
        }
    }

    // ── справжнє блокування ──
    WlSessionLock {
        id: lock
        locked: !root.preview
        WlSessionLockSurface {
            color: "black"
            LockView { anchors.fill: parent }
        }
    }

    // ── перегляд (звичайне вікно на весь екран) ──
    Loader {
        active: root.preview
        sourceComponent: PanelWindow {
            screen: { const o = Quickshell.env("NSHELL_SCREEN"); return (o && Quickshell.screens.find(x => x.name === o)) || Quickshell.screens[0] }
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "lock-preview"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: "black"
            LockView { anchors.fill: parent }
        }
    }
}
