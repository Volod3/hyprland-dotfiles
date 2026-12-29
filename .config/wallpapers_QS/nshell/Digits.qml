import QtQuick

// Годинник. Кожна цифра — у клітинці сталої ширини: нічого не сунеться, нова цифра м'яко проступає замість старої.
// Doto — крапковий; двокрапка намальована (рідна схожа на «‡»)
Row {
    id: d
    property string text: ""
    property int size: 20
    property int weight: doto ? Font.Black : Font.DemiBold
    property color color: S.text
    readonly property bool doto: S.digits === "Doto"
    readonly property real fsize: doto ? size : S.digits === "Unbounded" ? size * 0.68 : S.digits === "Risque" ? size * 1.05 : size * 0.84
    TextMetrics { id: tm; font.family: S.digits; font.pixelSize: d.fsize; font.weight: d.weight; text: "0" }
    Repeater {
        model: d.text.length
        Item {
            id: cell
            required property int index
            readonly property string ch: d.text.charAt(index)
            readonly property bool sep: ch === ":"
            property string shownCh: ch
            onChChanged: if (sep || shownCh === ":") shownCh = ch; else swap.restart()
            width: Math.ceil(sep ? d.size * 0.3 : tm.advanceWidth); height: Math.ceil(d.size * 1.2)
            SequentialAnimation {
                id: swap
                NumberAnimation { target: tx; property: "opacity"; to: 0; duration: 130; easing.type: Easing.InQuad }
                ScriptAction { script: cell.shownCh = cell.ch }
                NumberAnimation { target: tx; property: "opacity"; to: 1; duration: 260; easing.type: Easing.OutQuad }
            }
            Text {
                id: tx
                visible: !cell.sep; anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: cell.shownCh; color: d.color; font.family: S.digits; font.pixelSize: d.fsize; font.weight: d.weight
            }
            Repeater { model: cell.sep ? 2 : 0
                Rectangle { required property int index; readonly property int u: Math.max(2, Math.round(d.size * 0.1))
                            width: u; height: u; radius: d.doto ? u * 0.25 : u / 2; color: d.color; x: (cell.width - u) / 2; y: cell.height * (index ? 0.60 : 0.38) } }
        }
    }
}
