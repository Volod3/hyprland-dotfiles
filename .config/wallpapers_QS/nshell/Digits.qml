import QtQuick

// Годинник. Звичайний шрифт — рівні за шириною цифри; Doto — крапковий, з намальованою двокрапкою (рідна схожа на «‡»)
Row {
    id: d
    property string text: ""
    property int size: 20
    property int weight: doto ? Font.Black : Font.DemiBold
    property color color: S.text
    readonly property bool doto: S.digits === "Doto"
    readonly property real fsize: doto ? size : S.digits === "Unbounded" ? size * 0.68 : size * 0.84
    Text {
        visible: !d.doto; text: d.text; color: d.color
        font.family: S.digits; font.pixelSize: d.fsize; font.weight: d.weight; font.features: ({ "tnum": 1 })
        height: d.size * 1.25; verticalAlignment: Text.AlignVCenter
    }
    Repeater {
        model: d.doto ? d.text.split(":") : []
        Row {
            required property string modelData
            required property int index
            Item {
                visible: index > 0; width: d.size * 0.3; height: tx.height
                Repeater { model: 2
                    Rectangle { required property int index; readonly property int u: Math.max(2, Math.round(d.size * 0.1))
                                width: u; height: u; radius: u * 0.25; color: d.color; x: (parent.width - u) / 2; y: parent.height * (index ? 0.64 : 0.42) } }
            }
            Text { id: tx; text: modelData; color: d.color; font.family: S.digits; font.pixelSize: d.size; font.weight: d.weight }
        }
    }
}
