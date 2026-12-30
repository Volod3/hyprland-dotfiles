import QtQuick
import QtQuick.Effects

// «Добрий день, Voltimeter» — літери проступають хвилею з розмиття; під ними тонка лінія світла й дата.
//  shown: true — з'являється, false — розчиняється вгору
Item {
    id: g
    property bool shown: false
    property string name: Tr.t("друже")
    property string font: "Geologica"
    property string font2: "Geologica"
    property color accent: "#ffd9ec"
    property real size: 66
    readonly property int hour: new Date().getHours()
    readonly property string hello: (hour < 5 ? Tr.t("Доброї ночі") : hour < 12 ? Tr.t("Доброго ранку") : hour < 18 ? Tr.t("Добрий день") : Tr.t("Добрий вечір")) + ", " + name
    implicitWidth: row.width; implicitHeight: col.height
    Column {
        id: col
        spacing: g.size * 0.30
        Row {
            id: row
            Repeater {
                model: g.hello.length
                Item {
                    id: ch
                    required property int index
                    property real k: 0                                  // 0 — ще немає, 1 — на місці, 2 — розчинилась
                    width: t.implicitWidth; height: t.implicitHeight
                    Text {
                        id: t
                        text: g.hello.charAt(ch.index); color: "#ffffff"; font.family: g.font; font.pixelSize: g.size; font.weight: Font.Medium
                        opacity: ch.k <= 1 ? ch.k : Math.max(0, 2 - ch.k)
                        y: ch.k <= 1 ? g.size * 0.42 * (1 - ch.k) : -g.size * 0.3 * (ch.k - 1)
                        scale: ch.k <= 1 ? 1.16 - 0.16 * ch.k : 1
                        layer.enabled: ch.k > 0 && ch.k !== 1            // розмиття рахується лише поки літера рухається
                        layer.effect: MultiEffect { blurEnabled: true; blurMax: 32; blur: ch.k <= 1 ? 1 - ch.k : ch.k - 1; autoPaddingEnabled: true }
                    }
                    SequentialAnimation {
                        running: g.shown
                        PauseAnimation { duration: 38 * ch.index }
                        NumberAnimation { target: ch; property: "k"; from: 0; to: 1; duration: 900; easing.type: Easing.OutQuint }
                    }
                    SequentialAnimation {
                        id: out
                        PauseAnimation { duration: 14 * ch.index }
                        NumberAnimation { target: ch; property: "k"; to: 2; duration: 420; easing.type: Easing.InCubic }
                    }
                    Connections { target: g; function onShownChanged() { if (!g.shown) out.start() } }
                }
            }
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            height: 2; radius: 1; width: g.shown ? row.width * 0.62 : 0; opacity: g.shown ? 0.9 : 0
            Behavior on width { SequentialAnimation { PauseAnimation { duration: g.shown ? 420 : 0 } NumberAnimation { duration: 1300; easing.type: Easing.OutQuint } } }
            Behavior on opacity { NumberAnimation { duration: 420 } }
            gradient: Gradient { orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" } GradientStop { position: 0.5; color: g.accent } GradientStop { position: 1; color: "transparent" } }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            opacity: g.shown ? 0.82 : 0
            Behavior on opacity { SequentialAnimation { PauseAnimation { duration: g.shown ? 800 : 0 } NumberAnimation { duration: g.shown ? 800 : 300 } } }
            color: "#ffffff"; font.family: g.font2; font.pixelSize: g.size * 0.30; font.letterSpacing: 0.6
            text: { const d = new Date()
                    return [Tr.t("неділя"), Tr.t("понеділок"), Tr.t("вівторок"), Tr.t("середа"), Tr.t("четвер"), Tr.t("п’ятниця"), Tr.t("субота")][d.getDay()] + ", " + d.getDate() + " "
                         + [Tr.t("січня"), Tr.t("лютого"), Tr.t("березня"), Tr.t("квітня"), Tr.t("травня"), Tr.t("червня"), Tr.t("липня"), Tr.t("серпня"), Tr.t("вересня"), Tr.t("жовтня"), Tr.t("листопада"), Tr.t("грудня")][d.getMonth()] + "  ·  " + Qt.formatTime(d, "HH:mm") }
        }
    }
}
