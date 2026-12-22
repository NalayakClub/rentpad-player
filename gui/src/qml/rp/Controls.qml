import QtQuick
import rentpad.player
import "."

// Keyboard and mouse: click a button, then press the key you want.
Page {
    id: page
    property string listening
    property string note
    title: "Controls"
    intro: "Play with your keyboard and mouse, or plug in a controller and just start. Click any row, then press the key or mouse button you want."
    property bool inGame: false
    signal finished()
    Keys.onPressed: (e) => { if (inGame && e.key === Qt.Key_F1) { e.accepted = true; finished(); } }
    onBack: inGame ? finished() : root.closeDialog()

    function begin(action) { note = ""; listening = action; catcher.forceActiveFocus(); }
    function keyFor(action) { const k = RentPad.keys.find((e) => e.action === action); return k && k.inputs.length ? k.inputs[0] : "–"; }
    function done(result) { note = result; listening = ""; }

    Item {
        id: catcher
        width: parent.width; height: 0
        Keys.onPressed: (e) => {
            if (!page.listening) return;
            e.accepted = true;
            if (e.isAutoRepeat) return;
            page.done(RentPad.bindKey(page.listening, e.key));
        }
        onActiveFocusChanged: if (!activeFocus) page.listening = ""
    }
    Txt { width: parent.width; visible: page.note !== ""; color: Theme.amber; text: page.note }
    Setting { name: "Aim speed"; about: "F9 and F10 change it while you play"; Slide { width: 260; label: "Aim speed"; from: 0.02; to: 0.4; step: 0.01; value: RentPad.sensitivity; onMoved: (v) => RentPad.sensitivity = v } }
    Setting { name: "Look around with the mouse"; about: RentPad.mouseLook ? "Click the game to start, F8 gives the pointer back" : "The pointer stays on screen. Look with " + ["rs_up", "rs_left", "rs_down", "rs_right"].map(page.keyFor).join(" ") + ", or press F8 for the mouse"; Switch { label: "Look around with the mouse"; checked: RentPad.mouseLook; onToggled: (v) => RentPad.mouseLook = v } }
    Setting { name: "Flip up and down"; about: "Push the mouse forward to look down"; Switch { label: "Flip up and down"; checked: RentPad.invertY; onToggled: (v) => RentPad.invertY = v } }

    Repeater {
        model: ["Move", "Look", "Triggers", "Buttons", "D-pad"]
        Column {
            id: group
            required property string modelData
            required property int index
            width: parent.width
            spacing: 10
            topPadding: 14
            Txt { heading: true; font.pixelSize: 30; text: ({ Triggers: "Shoulders and triggers", Look: "Look with the keyboard" })[group.modelData] || group.modelData }
            Grid {
                width: parent.width
                columns: width > 700 ? 2 : 1
                columnSpacing: 12; rowSpacing: 10
                Repeater {
                    model: RentPad.keys.filter((k) => k.group === group.modelData)
                    Rectangle {
                        id: key
                        required property var modelData
                        readonly property bool waiting: page.listening === modelData.action
                        width: (parent.width - (parent.columns - 1) * 12) / parent.columns
                        height: 60
                        radius: 18
                        color: waiting ? "#33ff3d7e" : over.containsMouse || activeFocus ? Theme.panelHigh : "#b317122a"
                        border.width: waiting ? 2 : 1
                        border.color: waiting ? Theme.pink : over.containsMouse || activeFocus ? Theme.purple : Theme.line
                        activeFocusOnTab: true
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.label + ", " + modelData.inputs.join(", ")
                        Keys.onReturnPressed: page.begin(modelData.action)
                        Keys.onSpacePressed: page.begin(modelData.action)
                        Behavior on color { ColorAnimation { duration: Theme.quick } }
                        Txt { x: 20; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 16; text: key.modelData.label }
                        Row {
                            anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                            spacing: 6
                            Txt { visible: key.waiting; font.pixelSize: 15; color: Theme.pink; font.weight: Font.DemiBold; text: "Press a key…" }
                            Repeater { model: key.waiting ? [] : key.modelData.inputs; KeyCap { required property string modelData; text: modelData } }
                            Txt { visible: !key.waiting && !key.modelData.inputs.length; font.pixelSize: 15; color: Theme.faint; text: "Not set" }
                        }
                        MouseArea {
                            id: over
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: key.waiting ? Qt.AllButtons : Qt.LeftButton
                            onClicked: (e) => key.waiting ? page.done(RentPad.bindMouse(key.modelData.action, e.button)) : page.begin(key.modelData.action)
                        }
                    }
                }
            }
        }
    }
    Setting { name: "Always the same"; about: "F1 menu  ·  F8 free the mouse  ·  F9 slower aim  ·  F10 faster aim  ·  F11 full screen"; Btn { size: 15; text: "Put my keys back"; onClicked: { RentPad.resetKeys(); page.note = "Your keys are back to how they came."; } } }
}
