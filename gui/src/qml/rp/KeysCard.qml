import QtQuick
import rentpad.player
import "."

// The list F2 puts beside the game: the button the game asks for, what it does, and the key for it.
// It stays while you play and never takes a key itself.
Rectangle {
    id: card
    property int keySet: 0
    readonly property var all: RentPad.keys.filter((k) => k.set === keySet)
    function inputs(actions) { return actions.map((a) => { const k = all.find((e) => e.action === a); return k && k.inputs.length ? k.inputs[0] : "–"; }); }
    readonly property var rows: [
        ...(keySet === 1 ? [{ pad: "L", label: "Steer", inputs: inputs(["ls_left", "ls_right"]) }, ...(RentPad.gtaKeys ? [{ pad: "L", label: "Lean on a bike", inputs: inputs(["ls_up", "ls_down"]) }] : [])]
            : [{ pad: "L", label: keySet === 2 ? "Nose and roll" : "Move", inputs: inputs(["ls_up", "ls_left", "ls_down", "ls_right"]) }]),
        ...all.filter((k) => k.inputs.length && !/^(ls_|rs_|walk$|create$|ps$)/.test(k.action)).map((k) => ({ pad: k.pad, label: k.label, inputs: k.inputs.slice(0, 2) }))
    ]
    width: 470
    height: column.height + 32
    radius: 22
    color: "#e60f0b1c"
    border.color: "#552e2650"
    Column {
        id: column
        x: 18; y: 16
        width: parent.width - 36
        spacing: 3
        Item {
            width: parent.width; height: 34
            Txt { heading: true; font.pixelSize: 26; text: ["Walking", "Driving", "Flying"][card.keySet] + " keys" }
            Row { anchors.right: parent.right; spacing: 8; KeyCap { text: "F2" } Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 14; color: Theme.muted; text: "hides this" } }
        }
        Repeater {
            model: card.rows
            Item {
                id: line
                required property var modelData
                width: column.width
                height: Math.max(33, what.height)
                PadCap { id: pad; anchors.verticalCenter: parent.verticalCenter; scale: 0.85; transformOrigin: Item.Left; pad: line.modelData.pad }
                Txt { id: what; anchors { left: parent.left; leftMargin: 74; right: keys.left; rightMargin: 10; verticalCenter: parent.verticalCenter } font.pixelSize: 13; lineHeight: 0.95; text: line.modelData.label }
                Row { id: keys; anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 4
                    Repeater { model: line.modelData.inputs; KeyCap { required property string modelData; implicitHeight: 27; text: modelData } } }
            }
        }
    }
}
