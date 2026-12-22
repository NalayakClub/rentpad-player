import QtQuick
import "."

// This PC on the left, the host's PS5 on the right, and light running between them.
// It gets further across with every step, and breaks where something went wrong.
Item {
    id: line
    property real reach: 0.2          // how far the connection has got, 0..1
    property bool broken: false
    property bool done: false
    property string leftName: "This PC"
    property string rightName: "Host’s PS5"
    property bool animate: Theme.motion && visible
    implicitHeight: 210

    Behavior on reach { NumberAnimation { duration: 900; easing.type: Easing.InOutCubic } }
    readonly property real startX: 96
    readonly property real span: width - 192
    readonly property real midY: 74

    component End: Item {
        id: end
        property string name
        property bool lit
        property bool console: false
        width: 148; height: line.height
        Image { anchors.centerIn: disc; width: 260; height: 260; source: end.console ? "qrc:/rentpad/glow-purple.png" : "qrc:/rentpad/glow-pink.png"; opacity: end.lit ? 0.8 : 0.15; Behavior on opacity { NumberAnimation { duration: Theme.slow } } }
        Rectangle {
            id: disc
            anchors.horizontalCenter: parent.horizontalCenter
            y: line.midY - height / 2
            width: 112; height: 112; radius: 34
            color: Theme.panel
            border.width: 2
            border.color: end.lit ? (end.console ? Theme.purple : Theme.pink) : Theme.line
            Behavior on border.color { ColorAnimation { duration: Theme.slow } }
            // Plain drawings of a monitor and a console
            Item {
                anchors.centerIn: parent
                width: 56; height: 50
                visible: !end.console
                Rectangle { width: 56; height: 36; radius: 6; color: "transparent"; border.width: 3; border.color: Theme.ink }
                Mark { x: 21; y: 10; width: 16; height: 16; tint: Theme.pink }
                Rectangle { x: 24; y: 36; width: 8; height: 8; color: Theme.ink }
                Rectangle { x: 14; y: 44; width: 28; height: 4; radius: 2; color: Theme.ink }
            }
            Item {
                anchors.centerIn: parent
                width: 60; height: 56
                visible: end.console
                Rectangle { x: 17; y: 0; width: 26; height: 50; radius: 8; color: "transparent"; border.width: 3; border.color: Theme.ink }
                Rectangle { x: 28; y: 8; width: 4; height: 34; radius: 2; color: end.lit ? Theme.purple : Theme.faint; Behavior on color { ColorAnimation { duration: Theme.slow } } }
                Rectangle { x: 10; y: 52; width: 40; height: 4; radius: 2; color: Theme.ink }
            }
        }
        Txt { anchors { top: disc.bottom; topMargin: 14; horizontalCenter: parent.horizontalCenter } width: 180; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; maximumLineCount: 2; font.pixelSize: 17; font.weight: Font.DemiBold; text: end.name }
    }

    // Track
    Row {
        x: line.startX + 62
        y: line.midY - 2
        width: line.span - 124
        spacing: 8
        Repeater {
            model: Math.max(0, Math.floor((line.span - 124) / 16))
            Rectangle {
                required property int index
                readonly property real place: (index + 1) * 16 / (line.span - 124)
                width: 8; height: 4; radius: 2
                color: place <= line.reach ? (line.broken ? Theme.amber : Qt.rgba(1, 0.24 + 0.3 * (1 - place), 0.35 + 0.65 * place, 1)) : Theme.line
                y: line.broken && place > line.reach - 0.04 && place < line.reach + 0.06 ? 7 : 0
                Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutBounce } }
                Behavior on color { ColorAnimation { duration: Theme.medium } }
            }
        }
    }
    // Pulses
    Repeater {
        model: 4
        Item {
            id: pulse
            required property int index
            property real t: 0
            visible: line.animate && !line.broken
            x: line.startX + 62 + (line.span - 124) * line.reach * t
            y: line.midY
            opacity: Math.min(1, Math.sin(t * Math.PI) * 2.2)
            Image { anchors.centerIn: parent; width: 90; height: 90; source: pulse.index % 2 ? "qrc:/rentpad/glow-orange.png" : "qrc:/rentpad/glow-pink.png" }
            Mark { anchors.centerIn: parent; width: 15; height: 15 }
            SequentialAnimation on t {
                running: pulse.visible
                loops: Animation.Infinite
                PauseAnimation { duration: pulse.index * 380 }
                NumberAnimation { from: 0; to: 1; duration: 1500; easing.type: Easing.InOutQuad }
                PauseAnimation { duration: (3 - pulse.index) * 380 }
            }
        }
    }
    End { x: line.startX - 74; name: line.leftName; lit: !line.broken }
    End { x: line.width - line.startX - 74; name: line.rightName; lit: line.done || line.reach > 0.97 && !line.broken; console: true }
}
