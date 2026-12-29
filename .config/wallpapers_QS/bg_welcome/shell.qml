//@ pragma Env QSG_DISTANCEFIELD_ANTIALIASING=gray
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes

// ═══════════════════════════════════════════════════════════════════
//  Вхід без блокування: фільм (NSHELL_FILM=1 — перший вхід після ввімкнення) або коротке вітання з мелодією теми,
//  а тоді все плавно розкривається й видно робочий стіл. Запускає tools/remote-access session-start.
//  Коли екран одразу блокується, той самий фільм показує bg_lock.
//  Переглянути:  NSHELL_FILM=1 qs -p ~/.config/wallpapers_QS/bg_welcome/shell.qml
// ═══════════════════════════════════════════════════════════════════
ShellRoot {
    id: root
    ThemeColors { id: tc }
    readonly property string home: Quickshell.env("HOME")
    readonly property string qsDir: String(Qt.resolvedUrl("..")).replace("file://", "").replace(/\/$/, "")
    readonly property bool film: Quickshell.env("NSHELL_FILM") === "1"
    readonly property string userName: { const u = Quickshell.env("USER") || "друже"; return u.charAt(0).toUpperCase() + u.slice(1) }
    FileView { id: uf; path: root.home + "/.config/hypr/user-settings.json"; blockLoading: true; printErrors: false }
    FileView { id: sf; path: root.home + "/.config/wallpapers_QS/sounds/config.json"; blockLoading: true; printErrors: false }
    readonly property var ui: { try { return JSON.parse(uf.text()) } catch (e) { return ({}) } }
    readonly property var snd: { try { return JSON.parse(sf.text()) } catch (e) { return ({}) } }
    readonly property string fSans: ui["ui.font"] || "Geologica"
    readonly property string fHead: ui["ui.font_head"] || fSans
    property bool leaving: false
    function leave() { leaving = true; quitT.start() }
    Timer { id: quitT; interval: 900; onTriggered: waitQ.start() }
    Timer { id: waitQ; interval: 100; repeat: true; property int n: 0; onTriggered: if (!root.film || !root.sounding || ++n > 40) Qt.quit() }
    property bool sounding: false

    Variants {
        model: Quickshell.env("NSHELL_SCREEN") ? Quickshell.screens.filter(s => s.name === Quickshell.env("NSHELL_SCREEN")) : Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            readonly property bool first: modelData === Quickshell.screens[0] || !!Quickshell.env("NSHELL_SCREEN")
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "welcome"
            WlrLayershell.keyboardFocus: root.film && !root.leaving ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            color: "transparent"
            mask: root.film && !root.leaving ? null : none          // вітання мишу не перехоплює
            Region { id: none }
            Item {
                id: all
                anchors.fill: parent
                opacity: root.leaving ? 0 : 1; scale: root.leaving ? 1.05 : 1
                Behavior on opacity { NumberAnimation { duration: 800; easing.type: Easing.InOutCubic } }
                Behavior on scale { NumberAnimation { duration: 850; easing.type: Easing.InOutCubic } }
                focus: true
                Keys.onPressed: e => { if (filmL.item) filmL.item.skip(); e.accepted = true }
                Loader {
                    id: filmL
                    anchors.fill: parent; active: root.film
                    source: "Intro.qml"
                    onLoaded: {
                        item.qsDir = root.qsDir; item.theme = tc.themeId; item.name = root.userName; item.font = root.fHead; item.font2 = root.fSans; item.accent = Qt.tint(tc.accent, Qt.rgba(1, 1, 1, 0.5))
                        item.volume = win.first && root.snd.enabled !== false && root.ui["boot.film_sound"] !== false ? (root.snd.volume === undefined ? 0.7 : root.snd.volume) : 0
                        if (item.volume > 0) { root.sounding = true; item.quietChanged.connect(() => { root.sounding = false }) }
                        item.finished.connect(root.leave); item.ready = true
                    }
                    onStatusChanged: if (status === Loader.Error) root.leave()
                }
                Loader {
                    anchors.fill: parent; active: !root.film
                    sourceComponent: Item {
                        Rectangle { anchors.fill: parent; color: Qt.darker(tc.bg, 1.6) }
                        Repeater {                                    // два м'які кольорові світила теми
                            model: 2
                            Shape {
                                id: orb
                                required property int index
                                readonly property color c: index ? tc.accent2 : tc.accent
                                width: parent.height * 1.6; height: width
                                x: parent.width * (index ? 0.76 : 0.24) - width / 2; y: parent.height * (index ? 0.80 : 0.16) - width / 2
                                opacity: 0; scale: 0.8
                                NumberAnimation on opacity { to: 1; duration: 1600; easing.type: Easing.OutCubic }
                                NumberAnimation on scale { to: 1.12; duration: 4200; easing.type: Easing.OutCubic }
                                ShapePath {
                                    strokeWidth: -1; startX: 0; startY: 0
                                    fillGradient: RadialGradient { centerX: orb.width / 2; centerY: centerX; centerRadius: orb.width / 2; focalX: centerX; focalY: centerY
                                        GradientStop { position: 0; color: tc.a(orb.c, 0.26) } GradientStop { position: 0.5; color: tc.a(orb.c, 0.08) } GradientStop { position: 1; color: tc.a(orb.c, 0) } }
                                    PathLine { x: orb.width; y: 0 } PathLine { x: orb.width; y: orb.width } PathLine { x: 0; y: orb.width } PathLine { x: 0; y: 0 }
                                }
                            }
                        }
                        Greeting { id: hi; anchors.centerIn: parent; name: root.userName; font: root.fHead; font2: root.fSans; accent: tc.accent; size: 60; Component.onCompleted: shown = true }
                        Timer { running: true; interval: 2500; onTriggered: { hi.shown = false; root.leave() } }
                    }
                }
            }
        }
    }
    Component.onCompleted: if (!film) Quickshell.execDetached([qsDir + "/tools/sfx", "welcome"])
}
