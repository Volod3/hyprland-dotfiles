import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects

// ═══════════════════════════════════════════════════════════════════
//  Меню тем (Pause / Break): картки з мініатюрами шпалер, вибір стрілками / цифрами / мишею.
//  Застосування — коло з новими шпалерами розкривається від картки (зі світним кільцем),
//  під ним tools/theme перемикає шпалери й кольори всього інтерфейсу, тоді меню розчиняється.
//  qs -p ~/.config/wallpapers_QS/bg_themes/shell.qml ipc call themes toggle
// ═══════════════════════════════════════════════════════════════════
Scope {
    id: root

    readonly property string ctl: Quickshell.env("HOME") + "/.config/wallpapers_QS/tools/theme"
    property bool shown: false
    property var themes: []
    property int sel: 0
    readonly property int cw: Math.min(300, Math.floor(((Sh.screen ? Sh.screen.width : 1920) - 80) / Math.max(1, themes.length)) - 22)   // усі картки вміщаються в екран
    property real openedAt: 0

    // перехід
    property bool switching: false
    property var target: null
    property real revealR: 0
    property real revealX: 960
    property real revealY: 540
    property real veil: 1               // прозорість усього меню наприкінці переходу

    Connections { target: Sh; function onThemes() { if (root.shown) root.close(); else root.open() } }
    IpcHandler {
        target: "themes"
        function toggle(): void { if (root.shown) root.close(); else root.open() }
        function open(): void { root.open() }
        function close(): void { root.close() }
        // застосувати тему з анімацією (напр. з «Налаштувань»): меню відкривається й одразу запускає перехід
        function apply(id: string): void {
            if (!root.shown) root.open()
            root.pendingId = id
            pendingT.restart()
        }
    }
    property string pendingId: ""
    Timer {
        id: pendingT; interval: 500
        onTriggered: {
            const i = root.themes.findIndex(t => t.id === root.pendingId)
            if (i >= 0) root.apply(i, cards.itemAt(i))
        }
    }

    function open() {
        if (root.switching) return
        root.veil = 1
        root.revealR = 0
        root.target = null
        lister.running = false; lister.running = true
        root.openedAt = Date.now()
        root.shown = true
    }
    function close() { if (!root.switching) root.shown = false }

    Process {
        id: lister
        command: [root.ctl, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.themes = JSON.parse(text) } catch (e) { root.themes = [] }
                const i = root.themes.findIndex(t => t.current)
                root.sel = i >= 0 ? i : 0
            }
        }
    }
    Process { id: applier; onExited: settleT.start() }

    function apply(i, fromItem) {
        if (root.switching || i < 0 || i >= root.themes.length) return
        const t = root.themes[i]
        if (t.current) { root.close(); return }
        root.sel = i
        root.target = t
        // центр кола — центр картки
        if (fromItem) {
            const p = fromItem.mapToItem(null, fromItem.width / 2, fromItem.height / 2)
            root.revealX = p.x; root.revealY = p.y
        }
        root.switching = true
        begun = false
        lateT.restart()
        if (newWall.status === Image.Ready) begin()
    }
    // коло рушає, коли нові шпалери вже розпаковані — без затримки на першому кадрі
    property bool begun: false
    function begin() { if (begun || !switching) return; begun = true; lateT.stop(); revealA.restart() }
    Timer { id: lateT; interval: 900; onTriggered: root.begin() }
    // tools/theme — лише коли коло накрило весь екран: зміна кольорів і шрифтів усієї оболонки займає 0.2–0.4 с,
    // і раніше саме на стільки завмирало коло посеред руху. Тепер ця пауза припадає на нерухому картинку — її не видно.
    function commit() { applier.command = [root.ctl, "set", root.target.id]; applier.running = true }
    // справжні шпалери вантажаться асинхронно — чекаємо, тоді розчиняємо меню
    Timer { id: settleT; interval: 520; onTriggered: fadeA.restart() }
    NumberAnimation {
        id: revealA; target: root; property: "revealR"
        from: 0; to: Math.hypot(Math.max(root.revealX, 1920 - root.revealX), Math.max(root.revealY, 1080 - root.revealY)) + 60
        duration: 820; easing.type: Easing.InOutCubic
        onFinished: root.commit()
    }
    SequentialAnimation {
        id: fadeA
        NumberAnimation { target: root; property: "veil"; to: 0; duration: 520; easing.type: Easing.OutQuint }
        ScriptAction { script: { root.switching = false; root.shown = false; root.revealR = 0 } }
    }

    PanelWindow {
        id: win
        screen: Sh.screen
        visible: root.shown || backdrop.opacity > 0.01
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "nshell"
        WlrLayershell.keyboardFocus: root.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Item {
            id: stage
            anchors.fill: parent
            opacity: root.veil
            focus: root.shown

            Keys.onPressed: (e) => {
                if (root.switching) return
                const n = root.themes.length
                if (e.key === Qt.Key_Escape || e.key === Qt.Key_Pause) root.close()
                else if (e.key === Qt.Key_Left || e.key === Qt.Key_Up) root.sel = (root.sel + n - 1) % n
                else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down || e.key === Qt.Key_Tab) root.sel = (root.sel + 1) % n
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) root.apply(root.sel, cards.itemAt(root.sel))
                else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9 && e.key - Qt.Key_1 < n) root.apply(e.key - Qt.Key_1, cards.itemAt(e.key - Qt.Key_1))
                e.accepted = true
            }

            // ── затемнення ──
            Rectangle {
                id: backdrop
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, S.glass ? 0.58 : 0.82)
                opacity: root.shown ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
                MouseArea { anchors.fill: parent; onClicked: root.close() }
                // ледь кольорове сяйво теми, що вибрана
                Rectangle {
                    anchors.fill: parent
                    color: root.themes.length ? root.themes[root.sel].palette.accent : S.accent
                    opacity: 0.07
                    Behavior on color { ColorAnimation { duration: 400 } }
                }
            }

            // ── заголовок ──
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.5 - 220 + (root.shown ? 0 : -30)
                Behavior on y { NumberAnimation { duration: 420; easing.type: Easing.OutQuint } }
                opacity: root.shown && !root.switching ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 250 } }
                spacing: 6
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Tr.t("Теми")
                    color: "#ffffff"; font.pixelSize: S.hpx(46); font.family: S.dot; font.variableAxes: S.dotAxes
                }
                Text { font.family: S.sans;
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Tr.t("← → вибір   ·   Enter застосувати   ·   1–") + root.themes.length + Tr.t(" одразу   ·   Esc закрити")
                    color: Qt.rgba(1, 1, 1, 0.6); font.pixelSize: S.px(13)
                }
            }

            // ── картки ──
            Row {
                id: row
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.5 - 110
                spacing: 22
                Repeater {
                    id: cards
                    model: root.themes
                    Item {
                        id: card
                        required property var modelData
                        required property int index
                        readonly property var t: modelData
                        readonly property bool isSel: index === root.sel
                        readonly property bool isTarget: root.switching && root.target && root.target.id === t.id
                        width: root.cw; height: root.cw * 9 / 16 + 67

                        // поява по черзі: знизу вгору
                        property real enter: 0
                        Connections {
                            target: root
                            function onShownChanged() { if (root.shown) { card.enter = 0; enterA.restart() } }
                        }
                        Component.onCompleted: if (root.shown) enterA.restart()     // картки з'являються вже у відкритому меню
                        SequentialAnimation {
                            id: enterA
                            PauseAnimation { duration: 60 + card.index * 55 }
                            NumberAnimation { target: card; property: "enter"; to: 1; duration: 620; easing.type: Easing.OutQuint }
                        }
                        opacity: (root.switching ? (isTarget ? 1 : 0) : 1) * Math.min(1, enter * 1.4)
                        Behavior on opacity { enabled: root.switching; NumberAnimation { duration: 260 } }
                        transform: Translate { y: (1 - card.enter) * 70 + (card.isSel && !root.switching ? -14 : 0)
                                               Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } } }
                        scale: isTarget ? 1.08 : (isSel ? 1.06 : 0.94)
                        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }

                        // сяйво вибраної
                        Rectangle {
                            anchors.fill: thumbBox; anchors.margins: -10
                            radius: 26
                            color: "transparent"
                            border.width: 2
                            border.color: card.t.palette.accent
                            opacity: card.isSel ? 0.9 : 0
                            Behavior on opacity { NumberAnimation { duration: 220 } }
                            layer.enabled: true
                            layer.effect: MultiEffect { blurEnabled: true; blur: 0.6; blurMax: 24; brightness: 0.2 }
                        }
                        Rectangle {
                            id: thumbBox
                            width: root.cw; height: root.cw * 9 / 16; radius: 22
                            color: card.t.palette.bg
                            border.width: card.isSel ? 2 : 1
                            border.color: card.isSel ? card.t.palette.accent : Qt.rgba(1, 1, 1, 0.12)
                            Behavior on border.color { ColorAnimation { duration: 200 } }
                            Image {
                                id: thumb
                                anchors.fill: parent; anchors.margins: 2
                                source: "file://" + card.t.thumb
                                fillMode: Image.PreserveAspectCrop
                                visible: false
                                asynchronous: true
                                sourceSize.width: 600
                            }
                            Rectangle { id: thMask; anchors.fill: thumb; radius: 20; visible: false; layer.enabled: true }
                            MultiEffect {
                                anchors.fill: thumb; source: thumb
                                maskEnabled: true; maskSource: thMask
                                brightness: card.isSel ? 0.0 : -0.18
                                saturation: card.isSel ? 0.1 : -0.25
                                Behavior on brightness { NumberAnimation { duration: 220 } }
                                Behavior on saturation { NumberAnimation { duration: 220 } }
                            }
                            Glass { r: 22; rim: 0.75; lens: 10 }
                            // позначка «зараз»
                            Rectangle {
                                visible: card.t.current
                                anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 10
                                height: 24; radius: 12; width: curT.implicitWidth + 18
                                color: Qt.rgba(0, 0, 0, 0.55)
                                Text { font.family: S.sans; id: curT; anchors.centerIn: parent; text: Tr.t("зараз"); color: "#ffffff"; font.pixelSize: S.px(11) }
                            }
                            Text { font.family: S.sans;
                                anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 10
                                text: String(card.index + 1)
                                color: "#ffffff"; font.pixelSize: S.px(13); font.weight: Font.DemiBold
                                style: Text.Outline; styleColor: Qt.rgba(0, 0, 0, 0.5)
                            }
                        }
                        Column {
                            anchors.top: thumbBox.bottom; anchors.topMargin: 12
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 7
                            IconText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                icon: card.t.icon; text: Tr.t(card.t.name)
                                color: card.isSel ? "#ffffff" : Qt.rgba(1, 1, 1, 0.7)
                                font.pixelSize: S.px(15); font.weight: Font.DemiBold
                                font.family: S.sans
                            }
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 6
                                Repeater {
                                    model: [card.t.palette.accent, card.t.palette.accent2, card.t.palette.bg, card.t.palette.text]
                                    Rectangle {
                                        required property string modelData
                                        width: 14; height: 14; radius: 7
                                        color: modelData
                                        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.25)
                                    }
                                }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: if (!root.switching) root.sel = card.index
                            onClicked: root.apply(card.index, thumbBox)
                        }
                    }
                }
            }

            // ── перехід: коло з новими шпалерами, що розкривається ──
            Item {
                id: reveal
                anchors.fill: parent
                visible: root.switching
                Image {
                    id: newWall
                    anchors.fill: parent
                    source: root.target ? "file://" + root.target.preview : ""
                    fillMode: Image.PreserveAspectCrop
                    visible: false
                    asynchronous: true
                    onStatusChanged: if (status === Image.Ready && root.target) root.begin()
                    sourceSize.width: 1920
                }
                Item {
                    id: circleMask
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true
                    Rectangle {
                        x: root.revealX - root.revealR; y: root.revealY - root.revealR
                        width: root.revealR * 2; height: width; radius: width / 2
                        color: "black"
                    }
                }
                MultiEffect {
                    anchors.fill: parent
                    source: newWall
                    maskEnabled: true
                    maskSource: circleMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 0.25
                }
                // світне кільце по краю кола: кілька тонких обводок замість розмиття шару на весь екран — без ривка на старті
                Repeater {
                    model: [{ w: 2, a: 0.95, d: 0 }, { w: 7, a: 0.35, d: 3 }, { w: 16, a: 0.16, d: 8 }, { w: 34, a: 0.07, d: 17 }]
                    Rectangle {
                        required property var modelData
                        readonly property real rr: root.revealR + modelData.d
                        x: root.revealX - rr; y: root.revealY - rr
                        width: rr * 2; height: width; radius: width / 2
                        color: "transparent"
                        border.width: modelData.w
                        border.color: root.target ? root.target.palette.accent : S.accent
                        opacity: root.revealR > 10 ? modelData.a * Math.max(0, 1 - root.revealR / 2200) : 0
                    }
                }
                // назва нової теми — коротко по центру
                Text {
                    anchors.centerIn: parent
                    text: root.target ? Tr.t(root.target.name) : ""
                    color: "#ffffff"
                    font.pixelSize: S.hpx(64); font.family: S.dot; font.variableAxes: S.dotAxes
                    style: Text.Outline; styleColor: Qt.rgba(0, 0, 0, 0.35)
                    opacity: root.revealR > 900 ? Math.min(1, (root.revealR - 900) / 400) : 0
                    scale: 0.9 + 0.1 * opacity
                }
            }
        }
    }
}
