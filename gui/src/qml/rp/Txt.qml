import QtQuick
import "."

Text {
    property bool heading: false
    color: Theme.ink
    textFormat: Text.PlainText
    font.family: heading ? Theme.display : Theme.body
    font.weight: heading ? Font.Bold : Font.Medium
    font.pixelSize: 16
    wrapMode: Text.WordWrap
}
