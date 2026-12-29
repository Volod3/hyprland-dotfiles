import QtQuick

// Крапкові цифри (Doto) з намальованою двокрапкою: рідна двокрапка шрифту схожа на «‡»
Row {
    id: d
    property string text: ""
    property int size: 20
    property int weight: Font.Black
    property color color: S.text
    Repeater {
        model: d.text.split(":")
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
