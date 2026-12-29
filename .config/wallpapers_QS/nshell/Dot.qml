import QtQuick
// крапковий текст (заголовки, підписи розділів)
Text {
    color: S.text
    font.family: S.dot
    font.pixelSize: 18
    font.weight: Font.Medium
    font.variableAxes: S.dotAxes
    font.letterSpacing: 0.5
    textFormat: Text.PlainText
    verticalAlignment: Text.AlignVCenter
}
