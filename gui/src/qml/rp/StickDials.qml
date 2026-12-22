import QtQuick
import org.streetpea.chiaking
import rentpad.player
import "."

// Shows where both sticks are while they are being held in place, to start a car or pick a lock.
Rectangle {
    id: dials
    readonly property var at: Chiaki.session && Chiaki.session.sticks ? Chiaki.session.sticks : [0, 0, 0, 0]
    function keyFor(action) { const k = RentPad.keys.find((e) => e.set === 0 && e.action === action); return k && k.inputs.length ? k.inputs[0] : "–"; }
    width: row.width + 48
    height: row.height + 34
    radius: 28
    color: "#d90f0b1c"
    border.color: "#552e2650"
    component Dial: Column {
        property string name
        property string how
        property color tint
        property real px
        property real py
        spacing: 6
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 104; height: 104; radius: 52
            color: "#66000000"
            border.width: 3
            border.color: Math.hypot(px, py) > 0.95 ? tint : Theme.line
            Rectangle { x: 51; y: 14; width: 2; height: 76; color: Theme.line }
            Rectangle { x: 14; y: 51; width: 76; height: 2; color: Theme.line }
            Rectangle { width: 30; height: 30; radius: 15; color: tint; x: 37 + px * 36; y: 37 + py * 36 }
        }
        Txt { anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 15; font.weight: Font.DemiBold; wrapMode: Text.NoWrap; text: name }
        Txt { anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 14; color: Theme.muted; wrapMode: Text.NoWrap; text: how }
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 30
        Dial { name: "Left stick"; how: ["ls_up", "ls_left", "ls_down", "ls_right"].map(dials.keyFor).join(" "); tint: Theme.orange; px: dials.at[0]; py: dials.at[1] }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            KeyCap { anchors.horizontalCenter: parent.horizontalCenter; text: dials.keyFor("two_sticks") }
            Txt { anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 14; color: Theme.muted; wrapMode: Text.NoWrap; text: "when done" }
        }
        Dial { name: "Right stick"; how: Chiaki.window.mouseCaptured ? "Mouse" : ["rs_up", "rs_left", "rs_down", "rs_right"].map(dials.keyFor).join(" "); tint: Theme.pink; px: dials.at[2]; py: dials.at[3] }
    }
}
