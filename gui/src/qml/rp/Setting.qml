import QtQuick
import "."

// One line on a settings page: what it is on the left, the control on the right.
Rectangle {
    id: row
    property string name
    property string about
    default property alias control: slot.data
    width: parent ? parent.width : 600
    height: Math.max(words.height, slot.childrenRect.height) + 34
    radius: 18
    color: "#b317122a"
    border.color: Theme.line
    Column {
        id: words
        anchors { left: parent.left; leftMargin: 22; verticalCenter: parent.verticalCenter }
        width: parent.width - slot.childrenRect.width - 66
        spacing: 3
        Txt { width: parent.width; font.pixelSize: 17; font.weight: Font.DemiBold; text: row.name }
        Txt { width: parent.width; font.pixelSize: 14; color: Theme.muted; text: row.about; visible: text }
    }
    Item {
        id: slot
        anchors { right: parent.right; rightMargin: 22; verticalCenter: parent.verticalCenter }
        width: childrenRect.width
        height: childrenRect.height
    }
}
