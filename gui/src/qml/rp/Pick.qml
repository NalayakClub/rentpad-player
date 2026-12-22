import QtQuick
import "."

// A few choices side by side. options: [{ value, label }]
Rectangle {
    id: pick
    property var options: []
    property var value
    signal picked(var value)
    readonly property int index: options.findIndex((o) => o.value === value)
    implicitWidth: row.implicitWidth + 8
    implicitHeight: 42
    radius: 21
    color: "#cc17122a"
    border.color: Theme.line
    Rectangle {
        readonly property Item target: pick.index >= 0 && choices.count > pick.index ? choices.itemAt(pick.index) : null
        visible: target !== null
        x: target ? row.x + target.x : 0
        y: 4
        width: target ? target.width : 0
        height: parent.height - 8
        radius: height / 2
        color: Theme.pink
        Behavior on x { NumberAnimation { duration: Theme.medium; easing.type: Easing.OutCubic } }
        Behavior on width { NumberAnimation { duration: Theme.medium; easing.type: Easing.OutCubic } }
    }
    Row {
        id: row
        x: 4; y: 4
        Repeater {
            id: choices
            model: pick.options
            Item {
                id: opt
                required property var modelData
                required property int index
                width: name.implicitWidth + 32
                height: pick.height - 8
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData.label
                Accessible.checked: pick.index === index
                Keys.onSpacePressed: pick.picked(modelData.value)
                Keys.onReturnPressed: pick.picked(modelData.value)
                Txt {
                    id: name
                    anchors.centerIn: parent
                    text: opt.modelData.label
                    wrapMode: Text.NoWrap
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    font.underline: opt.activeFocus
                    color: pick.index === opt.index ? "#1a0612" : hover.containsMouse ? Theme.ink : Theme.muted
                }
                MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pick.picked(opt.modelData.value) }
            }
        }
    }
}
