import QtQuick
import "."

Rectangle {
    id: cap
    property string text
    property bool lit: false
    implicitWidth: Math.max(34, label.implicitWidth + 20)
    implicitHeight: 32
    radius: 8
    color: lit ? Theme.pink : Theme.panelHigh
    border.color: lit ? Theme.pink : "#4a3f75"
    Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 } height: 3; radius: 2; color: "#33000000" }
    Txt { id: label; anchors.centerIn: parent; anchors.verticalCenterOffset: -1; text: cap.text; wrapMode: Text.NoWrap; font.pixelSize: 14; font.weight: Font.DemiBold; color: cap.lit ? "#1a0612" : Theme.ink }
}
