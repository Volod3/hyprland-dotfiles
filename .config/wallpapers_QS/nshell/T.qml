import QtQuick
// звичайний текст
Text {
    color: S.text
    font.family: S.sans; font.features: ({ "tnum": 1 })
    font.pixelSize: S.px(13)
    font.weight: Font.Medium
    elide: Text.ElideRight
    textFormat: Text.PlainText
    verticalAlignment: Text.AlignVCenter
}
