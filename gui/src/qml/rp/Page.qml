import QtQuick
import "."

// Frame for the pages behind the top bar: title, back button, scrolling content.
FocusScope {
    id: page
    property string title
    property string intro
    default property alias content: column.data
    signal back()
    Keys.onEscapePressed: back()

    Backdrop { anchors.fill: parent }
    Btn { id: backButton; x: 28; y: 24; text: "‹  Back"; kind: "soft"; size: 15; focus: true; onClicked: page.back() }
    Flickable {
        id: flick
        anchors { fill: parent; topMargin: 84 }
        contentHeight: column.height + 60
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: column
            width: Math.min(920, flick.width - 80)
            x: (flick.width - width) / 2
            spacing: 18
            Txt { heading: true; font.pixelSize: 52; text: page.title; width: parent.width }
            Txt { color: Theme.muted; font.pixelSize: 17; text: page.intro; width: Math.min(parent.width, 680); visible: text }
        }
    }
    Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: 6
        width: 5; radius: 3
        color: Theme.line
        visible: flick.contentHeight > flick.height
        y: flick.y + flick.visibleArea.yPosition * flick.height
        height: flick.visibleArea.heightRatio * flick.height
    }
}
