import QtQuick
import "."

FocusScope {
    id: sw
    property bool checked: false
    property string label
    signal toggled(bool value)
    implicitWidth: 52
    implicitHeight: 30
    activeFocusOnTab: true
    Accessible.role: Accessible.CheckBox
    Accessible.name: label
    Accessible.checked: checked
    Keys.onSpacePressed: toggled(!checked)
    Keys.onReturnPressed: toggled(!checked)
    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: sw.checked ? Theme.pink : Theme.panelHigh
        border.color: sw.activeFocus ? Theme.ink : sw.checked ? Theme.pink : "#4a3f75"
        Behavior on color { ColorAnimation { duration: Theme.quick } }
        Rectangle {
            width: 22; height: 22; radius: 11
            y: 4
            x: sw.checked ? parent.width - width - 4 : 4
            color: sw.checked ? "white" : Theme.muted
            Behavior on x { NumberAnimation { duration: Theme.quick; easing.type: Easing.OutBack } }
        }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sw.toggled(!sw.checked) }
}
