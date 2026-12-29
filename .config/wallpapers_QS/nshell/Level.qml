import QtQuick

// Смуга рівня у віконці гучності / яскравості. Кожна тема малює її по-своєму:
//   Неон — трубка, що світиться · Синтвейв — індикатор касетника · Гори — гірський профіль · Reflux — пляшка з напоєм · решта — скляна смуга
Item {
    id: lv
    property real value: 0
    property bool muted: false
    readonly property string kind: S.user["fx.skin"] === false ? "" : S.themeId
    readonly property bool blocks: kind === "synthwave" || kind === "mountains"
    width: 200; height: 12
    Repeater {                                              // блоки касетника / хребет
        model: lv.blocks ? 20 : 0
        Rectangle {
            required property int index
            readonly property bool mt: lv.kind === "mountains"
            readonly property real v: Math.max(0, Math.min(1, lv.value * 20 - index))
            x: index * 10; width: mt ? 8 : 7; radius: mt ? 2 : 1.5; anchors.bottom: parent.bottom; anchors.bottomMargin: mt ? -8 : -3
            height: mt ? 7 + 15 * (index / 19) + 5 * Math.abs(Math.sin(index * 1.7)) : 18
            color: lv.muted ? S.sub : mt ? Qt.tint(S.accent, S.a("#ffffff", index / 26)) : index > 16 ? S.warn : index > 11 ? S.accent2 : S.accent
            opacity: 0.14 + 0.86 * v * (lv.muted ? 0.3 : 1)
            Behavior on opacity { NumberAnimation { duration: 110 } }
        }
    }
    Rectangle { visible: !lv.blocks; anchors.fill: parent; radius: 6; color: S.card; Glass { rim: 0.35; lens: 3; style: 0 } }
    Rectangle { visible: lv.kind === "neon" && lv.value > 0 && !lv.muted; x: -5; y: -5; width: fill.width + 10; height: 22; radius: 11; color: S.a(S.accent, 0.20) }
    Rectangle {
        id: fill
        visible: !lv.blocks && lv.value > 0; height: 12; radius: 6; width: Math.max(12, parent.width * Math.min(1, lv.value)); color: lv.muted ? S.sub : S.accent; clip: true
        gradient: lv.muted || !["neon", "reflux"].includes(lv.kind) ? null : lv.kind === "neon" ? gN : gR
        Gradient { id: gN; orientation: Gradient.Horizontal; GradientStop { position: 0; color: S.accent } GradientStop { position: 1; color: S.accent2 } }
        Gradient { id: gR; GradientStop { position: 0; color: "#ffc4e2" } GradientStop { position: 0.3; color: S.accent } GradientStop { position: 1; color: "#b0207c" } }
        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }
        Rectangle { visible: lv.kind === "neon"; x: 5; y: 5; width: parent.width - 10; height: 2; radius: 1; color: "#ffffff"; opacity: 0.75 }
        Repeater { model: lv.kind === "reflux" ? 9 : 0         // бульбашки спливають, коли доливаєш
            Rectangle { id: bb; required property int index; property real t: 0; readonly property real px: 14 + index * 21 + 5 * Math.sin(index * 2.3); width: 3 + index % 3; height: width; radius: width / 2; color: "#90ffffff"; x: px; y: 11 - 11 * t; opacity: 1 - t * 0.7
                        Connections { target: lv; function onValueChanged() { bt.restart() } }
                        NumberAnimation { id: bt; target: bb; property: "t"; from: 0; to: 1; duration: 500 + bb.index % 4 * 140; easing.type: Easing.OutQuad } } }
        Glass { rim: 0.7; lens: 3; style: 0 }
    }
}
