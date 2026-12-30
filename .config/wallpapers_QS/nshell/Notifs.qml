import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Сповіщення: сервер, спливні картки, центр (замість swaync)
//  ПКМ / свайп по картці — закрити. «Не турбувати» пропускає лише критичні.
// ═══════════════════════════════════════════════════════════════════
Scope {
    id: root
    property var toasts: []                // те, що зараз спливає
    property var times: ({})
    readonly property var all: srv.trackedNotifications.values.slice().reverse()
    onAllChanged: Sh.total = all.length

    FileView { id: dndF; path: S.home + "/.cache/nshell-dnd"; blockLoading: true; printErrors: false }
    Component.onCompleted: Sh.dnd = dndF.text().trim() === "1"
    Connections { target: Sh
        function onDndChanged() { dndF.setText(Sh.dnd ? "1" : "0") }
        function onActiveChanged() { if (Sh.active === "notifs") { Sh.unread = 0; root.toasts = [] } }
    }
    IpcHandler {
        target: "notifs"
        function toggle(): void { Sh.toggle("notifs") }
        function clear(): void { root.clear() }
        function dnd(a: string): string { if (a === "on") Sh.dnd = true; else if (a === "off") Sh.dnd = false; else if (a === "toggle") Sh.dnd = !Sh.dnd; return Sh.dnd ? "true" : "false" }
    }
    function clear() { for (const n of srv.trackedNotifications.values.slice()) n.dismiss(); Sh.unread = 0 }
    onToastsChanged: if (!toasts.length) bye.restart()
    Timer { id: bye; interval: 300 }        // дати останній картці плавно піти
    function hide(n) { root.toasts = root.toasts.filter(x => x !== n) }

    NotificationServer {
        id: srv
        keepOnReload: true; actionsSupported: true; bodyMarkupSupported: true; imageSupported: true; persistenceSupported: true; bodyHyperlinksSupported: true
        onNotification: n => {
            n.tracked = true
            const t = root.times; t[n.id] = Date.now(); root.times = t
            n.closed.connect(() => root.hide(n))
            const crit = n.urgency === NotificationUrgency.Critical
            if (crit && n.appName !== Tr.t("Батарея") && n.appName !== Tr.t("Живлення")) Sh.tool(["sfx", "error"])
            if (n.lastGeneration) return
            if (Sh.active !== "notifs") Sh.unread++
            if (!Sh.dnd && !crit && n.appName !== Tr.t("Знімок екрана") && n.appName !== Tr.t("Таймер")) {      // Nothing: сповіщення засвічує Glyph; звук — за бажанням
                if (S.user["sound.notify"] === true) Sh.tool(["sfx", "notify"]); else { Sh.glyph("notify"); Sh.fx("notify") }
            }
            if (!Sh.dnd || crit) root.toasts = [n].concat(root.toasts.filter(x => x.id !== n.id)).slice(0, 4)
        }
    }

    component Card: Rectangle {
        id: c
        required property var n
        property bool toast: false
        signal gone()
        readonly property bool crit: n && n.urgency === NotificationUrgency.Critical
        readonly property bool shot: !!n && n.appName === Tr.t("Знімок екрана")
        // справжній файл беремо напряму: провайдер значків віддавав знімок розміром у кілька пікселів
        readonly property string pic: {
            if (!n) return ""
            const m = /^(?:image:\/\/icon\/|file:\/\/)?(\/.+)$/.exec(n.image || n.appIcon || "")
            if (m) return "file://" + m[1].split("/").map(x => encodeURIComponent(decodeURIComponent(x))).join("/")
            const k = /^image:\/\/icon\/([^?]+)/.exec(n.image || "")            // назва значка: якщо в темі його нема — порожньо, а не рожево-чорна шахівниця
            return n.image && !k ? n.image : k || n.appIcon ? Quickshell.iconPath(k ? decodeURIComponent(k[1]) : n.appIcon, true) : ""
        }
        // батарея й живлення — значок самої оболонки в кольорі теми; так само програми, що прислали неіснуючий значок
        readonly property bool power: !!n && (n.appName === Tr.t("Батарея") || n.appName === Tr.t("Живлення"))
        readonly property string glyph: {
            if (!n || (!power && (pic !== "" || !(n.image || n.appIcon)))) return ""
            const i = n.image + " " + n.appIcon
            return !power ? "󰂚" : /charged/.test(i) ? "󰂅" : /empty/.test(i) ? "󰂎" : /caution/.test(i) ? "󰂃" : /low/.test(i) ? "󰁻" : "󰁹"
        }
        height: col.implicitHeight + 26
        radius: S.rCard + 4
        color: toast ? "transparent" : S.card
        Glass { tint: c.toast ? S.panel : "transparent"; rim: c.toast ? 0.95 : 0.42; lens: c.toast ? 12 : 8; glow: c.crit ? S.a(S.warn, 0.9) : S.a(S.accent, 0.25) }
        HoverHandler { id: hov }
        readonly property bool hovered: hov.hovered
        MouseArea {
            anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor
            drag.target: c; drag.axis: Drag.XAxis; drag.filterChildren: true
            onReleased: if (Math.abs(c.x) > 90) { c.n.dismiss() } else c.x = 0
            onClicked: m => {
                if (m.button === Qt.RightButton) { c.n.dismiss(); return }
                const a = c.n.actions.find(x => x.identifier === "default")
                if (a) { a.invoke(); if (Sh.active === "notifs") Sh.close() }
                c.gone()
            }
        }
        Column {
            id: col
            x: 14; y: 13; width: parent.width - 28; spacing: 10
            Rectangle {
                visible: c.shot; width: parent.width; height: 168; radius: 14; color: S.a("#000000", 0.35); clip: true
                Image { anchors.fill: parent; anchors.margins: 6; source: c.shot ? c.pic : ""; fillMode: Image.PreserveAspectFit; asynchronous: true; sourceSize.width: 720; mipmap: true }
                Glass { rim: 0.4; lens: 6 }
            }
            Row {
                width: parent.width; spacing: 12
                Rectangle {
                    id: av; visible: (c.pic !== "" || c.glyph !== "") && !c.shot
                    width: 40; height: 40; radius: 12; color: S.cardHi
                    RoundImage { visible: c.glyph === ""; anchors.fill: parent; source: c.glyph === "" ? c.pic : ""; radius: 12; maxSide: 96 }
                    Ic { visible: c.glyph !== ""; anchors.centerIn: parent; text: c.glyph; font.pixelSize: 21; color: c.crit ? S.warn : S.accent }
                }
                Column {
                    width: parent.width - (av.visible ? 52 : 0); spacing: 3
                    Item {
                        width: parent.width; height: 16
                        Rectangle { id: rd; visible: c.crit; width: 7; height: 7; radius: 4; color: S.red; anchors.verticalCenter: parent.verticalCenter }
                        T { x: rd.visible ? 14 : 0; width: parent.width - 60 - x; height: parent.height; text: c.n ? c.n.appName : ""; color: S.sub; font.pixelSize: S.px(11) }
                        T {
                            anchors.right: parent.right; height: parent.height; color: S.sub; font.pixelSize: S.px(11)
                            text: { const s = Math.floor((mins.date.getTime() - (c.n ? root.times[c.n.id] || Date.now() : 0)) / 60000)
                                    return s < 1 ? Tr.t("щойно") : s < 60 ? s + Tr.t(" хв") : s < 1440 ? Math.floor(s / 60) + Tr.t(" год") : Math.floor(s / 1440) + Tr.t(" дн") }
                        }
                    }
                    T { width: parent.width; text: c.n ? c.n.summary : ""; font.weight: Font.DemiBold; font.pixelSize: S.px(14); wrapMode: Text.Wrap; maximumLineCount: 2 }
                    T { width: parent.width; visible: text !== ""; text: c.n ? c.n.body : ""; textFormat: Text.StyledText; color: S.text; opacity: 0.8; wrapMode: Text.Wrap
                        maximumLineCount: c.hovered ? 12 : 3; onLinkActivated: u => Quickshell.execDetached(["xdg-open", u]) }
                }
            }
            Row {
                id: acts
                readonly property var list: c.n ? c.n.actions.filter(a => a.identifier !== "default") : []
                visible: list.length > 0; spacing: 6
                Repeater {
                    model: acts.list
                    Rectangle {
                        required property var modelData
                        height: 32; radius: 16; width: Math.min(170, at.implicitWidth + 28)
                        color: am.containsMouse ? S.accent : S.cardHi
                        T { id: at; anchors.centerIn: parent; width: Math.min(implicitWidth, 146); text: modelData.text; font.pixelSize: S.px(12); font.weight: Font.DemiBold; color: am.containsMouse ? S.onAccent : S.text }
                        MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { modelData.invoke(); c.gone() } }
                    }
                }
            }
        }
    }
    SystemClock { id: mins; precision: SystemClock.Minutes }

    // ═════════ спливні ═════════
    LazyLoader {
        active: root.toasts.length > 0 || bye.running
        PanelWindow {
            screen: Sh.screen
            anchors { top: true; right: true }
            margins { top: S.top; right: 10 }
            implicitWidth: 380
            implicitHeight: 760
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "nshell"
            mask: Region { item: tl }
            ListView {
                id: tl
                width: parent.width; height: Math.min(contentHeight, parent.height); spacing: 8; interactive: false
                model: ScriptModel { values: root.toasts }
                add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: S.mid } NumberAnimation { property: "x"; from: 120; to: 0; duration: 620; easing.type: Easing.OutBack; easing.overshoot: 0.7 } NumberAnimation { property: "scale"; from: 0.86; to: 1; duration: 520; easing.type: Easing.OutQuint } }
                remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 200 } NumberAnimation { property: "x"; to: 60; duration: 240; easing.type: Easing.InQuad } }
                // два сповіщення майже водночас: зсув обриває появу попередньої картки — доводимо її до кінця, інакше лишалась невидима діра
                displaced: Transition { NumberAnimation { property: "y"; duration: S.mid; easing.type: Easing.OutQuint } NumberAnimation { property: "opacity"; to: 1; duration: S.mid } NumberAnimation { properties: "x"; to: 0; duration: 420; easing.type: Easing.OutQuint } NumberAnimation { property: "scale"; to: 1; duration: 420; easing.type: Easing.OutQuint } }
                delegate: Card {
                    id: tc
                    required property var modelData
                    n: modelData; toast: true; width: 380
                    onGone: root.hide(n)
                    Timer {
                        running: !tc.hovered && !tc.crit
                        interval: tc.n && tc.n.expireTimeout > 0 ? Math.max(1500, tc.n.expireTimeout) : tc.n && tc.n.urgency === NotificationUrgency.Low ? 4000 : 7000
                        onTriggered: { const m = tc.n; root.hide(m); if (m && m.transient) m.expire() }
                    }
                }
            }
        }
    }

    // ═════════ центр ═════════
    Sheet {
        name: "notifs"; side: "right"; w: 420
        body: Component {
            Column {
                spacing: 12
                focus: true
                Component.onCompleted: forceActiveFocus()
                Item {
                    width: parent.width; height: 40
                    Dot { height: parent.height; text: Tr.t("Сповіщення"); font.pixelSize: S.hpx(27) }
                    Row {
                        anchors.right: parent.right; spacing: 8
                        Round { icon: Sh.dnd ? "󰂛" : "󰂚"; on: Sh.dnd; onClicked: Sh.dnd = !Sh.dnd }
                        Round { icon: "󰆴"; visible: root.all.length > 0; onClicked: root.clear() }
                    }
                }
                Item {
                    visible: root.all.length === 0
                    width: parent.width; height: 170
                    Dot { anchors.centerIn: parent; text: Tr.t("Тут порожньо"); color: S.sub; font.pixelSize: S.hpx(21) }
                }
                ListView {
                    visible: root.all.length > 0
                    width: parent.width; height: Math.min(contentHeight, 860); spacing: 8; clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: ScriptModel { values: root.all }
                    displaced: Transition { NumberAnimation { property: "y"; duration: S.mid; easing.type: Easing.OutQuint } }
                    delegate: Card { required property var modelData; n: modelData; width: ListView.view.width }
                }
            }
        }
    }
}
