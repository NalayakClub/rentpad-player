import QtQuick
import "."

// A short message at the bottom of the window.
Rectangle {
    id: toast
    function show(title, text) { heading.text = title; body.text = text; timer.restart(); }
    width: Math.min(620, parent ? parent.width - 60 : 620)
    height: words.height + 34
    radius: 22
    color: Theme.panelHigh
    border.color: Theme.pink
    opacity: timer.running ? 1 : 0
    visible: opacity > 0
    transform: Translate { y: timer.running ? 0 : 20; Behavior on y { NumberAnimation { duration: Theme.medium; easing.type: Easing.OutCubic } } }
    Behavior on opacity { NumberAnimation { duration: Theme.medium } }
    Column {
        id: words
        anchors { left: parent.left; right: parent.right; margins: 24; verticalCenter: parent.verticalCenter }
        spacing: 3
        Txt { id: heading; width: parent.width; font.pixelSize: 17; font.weight: Font.Bold; Accessible.role: Accessible.AlertMessage }
        Txt { id: body; width: parent.width; font.pixelSize: 15; color: Theme.muted; visible: text }
    }
    Timer { id: timer; interval: 6000 }
}
