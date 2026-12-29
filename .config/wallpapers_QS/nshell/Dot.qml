import QtQuick
// крапковий текст (заголовки, підписи розділів)
Text {
    color: S.text
    font.family: S.dot
    font.pixelSize: S.hpx(18)
    font.weight: Skin.headW
    font.variableAxes: S.dotAxes
    font.letterSpacing: S.dot === "Handjet" ? 0.5 : 0
    textFormat: Text.PlainText
    verticalAlignment: Text.AlignVCenter
}
