import QtQuick
import org.streetpea.chiaking
import rentpad.player
import "."

// The handful of keys worth knowing before the game appears.
Row {
    id: strip
    spacing: 28
    function keyFor(action) { const k = RentPad.keys.find((e) => e.action === action); return k && k.inputs.length ? k.inputs[0] : "–"; }
    readonly property var items: Chiaki.controllers.length ? [
        { keys: ["F1"], label: "Menu" }, { keys: ["F11"], label: "Full screen" }
    ] : [
        { keys: ["ls_up", "ls_left", "ls_down", "ls_right"].map(keyFor), label: "Move" },
        { keys: [keyFor("driving_keys")], label: "Driving keys" },
        { keys: ["F2"], label: "Show all keys" },
        { keys: ["F8"], label: "Free the mouse" },
        { keys: ["F1"], label: "Menu" }
    ]
    Repeater {
        model: strip.items
        Column {
            id: item
            required property var modelData
            spacing: 8
            Row { spacing: 5; anchors.horizontalCenter: parent.horizontalCenter; Repeater { model: item.modelData.keys; KeyCap { required property string modelData; text: modelData } } }
            Txt { anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 14; color: Theme.muted; wrapMode: Text.NoWrap; text: item.modelData.label }
        }
    }
}
