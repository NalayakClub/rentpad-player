import QtQuick
import org.streetpea.chiaking
import rentpad.player
import "."

// Keyboard and mouse: click a button, then press the key you want.
Page {
    id: page
    property string listening
    property string note
    title: "Controls"
    intro: "A DualSense feels best: plug it in and just start. To play with your keyboard and mouse, click any row, then press the key or mouse button you want."
    property bool inGame: false
    property int keySet: inGame && Chiaki.session && Chiaki.session.keySet ? Chiaki.session.keySet : 0
    readonly property var all: RentPad.keys
    readonly property var shown: all.filter((k) => k.set === keySet)
    signal finished()
    Keys.onPressed: (e) => { if (inGame && e.key === Qt.Key_F1) { e.accepted = true; finished(); } }
    onBack: inGame ? finished() : root.closeDialog()

    function begin(action) { note = ""; listening = action; catcher.forceActiveFocus(); }
    function keyFor(action) { const k = shown.find((e) => e.action === action); return k && k.inputs.length ? k.inputs[0] : "–"; }
    function anyKey(action) { const k = all.find((e) => e.set === 0 && e.action === action); return k && k.inputs.length ? k.inputs[0] : "–"; }
    function done(result) { note = result; listening = ""; }

    Item {
        id: catcher
        width: parent.width; height: 0
        Keys.onPressed: (e) => {
            if (!page.listening) return;
            e.accepted = true;
            if (e.isAutoRepeat) return;
            page.done(RentPad.bindKey(page.keySet, page.listening, e.key));
        }
        onActiveFocusChanged: if (!activeFocus) page.listening = ""
    }
    Txt { width: parent.width; visible: page.note !== ""; color: Theme.amber; text: page.note }
    Setting { name: "Keys for"; about: RentPad.gtaKeys ? "Laid out like GTA on a PC, with names from GTA 6" : "Good for most games"
        Pick { value: RentPad.gtaKeys; options: [{ value: true, label: "GTA" }, { value: false, label: "Other games" }]; onPicked: (v) => { page.keySet = 0; page.listening = ""; RentPad.gtaKeys = v; } } }
    Setting { name: "Show the keys while you play"; about: "Press F2 in the game. Press it again to hide them"; KeyCap { text: "F2" } }
    Setting { name: "Show your key on the game’s buttons"; about: "When the game asks for a controller button, your key for it appears there instead"; Switch { label: "Show your key on the game’s buttons"; checked: RentPad.hints.wanted; onToggled: (v) => RentPad.hints.wanted = v } }
    Setting { visible: RentPad.gtaKeys; name: "Change to the driving keys by itself"; about: "In a car, the keys change without pressing anything. Planes, boats and bicycles still need " + page.anyKey("flying_keys") + " or " + page.anyKey("driving_keys"); Switch { label: "Change to the driving keys by itself"; checked: RentPad.autoKeys; onToggled: (v) => RentPad.autoKeys = v } }
    Setting { visible: RentPad.gtaKeys; name: "Fly with the mouse"; about: "Pull the mouse back to climb, push it forward to dive, move it sideways to lean"; Switch { label: "Fly with the mouse"; checked: RentPad.flyWithMouse; onToggled: (v) => RentPad.flyWithMouse = v } }
    Setting { name: "Look speed"; about: "How fast the mouse turns the camera. F9 and F10 change it while you play"; Slide { width: 260; label: "Look speed"; from: 0.2; to: 3; step: 0.1; value: RentPad.lookSpeed; onMoved: (v) => RentPad.lookSpeed = v } }
    Setting { name: "Aim speed"; about: "Compared with looking, while you aim. F9 and F10 change it while aiming"; Slide { width: 260; label: "Aim speed"; from: 0.2; to: 1.5; step: 0.05; value: RentPad.aimSpeed; onMoved: (v) => RentPad.aimSpeed = v } }
    Setting { name: "Look around with the mouse"; about: RentPad.mouseLook ? "Click the game to start, F8 gives the pointer back" : "The pointer stays on screen. Look with " + ["rs_up", "rs_left", "rs_down", "rs_right"].map(page.keyFor).join(" ") + ", or press F8 for the mouse"; Switch { label: "Look around with the mouse"; checked: RentPad.mouseLook; onToggled: (v) => RentPad.mouseLook = v } }
    Setting { name: "Flip up and down"; about: "Push the mouse forward to look down"; Switch { label: "Flip up and down"; checked: RentPad.invertY; onToggled: (v) => RentPad.invertY = v } }

    Item {
        width: parent.width; height: tabs.height + 14
        Pick {
            id: tabs
            anchors.bottom: parent.bottom
            value: page.keySet
            options: [{ value: 0, label: "Walking" }, { value: 1, label: "Driving" }, { value: 2, label: "Flying" }].filter((o) => page.all.some((k) => k.set === o.value))
            onPicked: (v) => { page.listening = ""; page.keySet = v; }
        }
        Txt { anchors { left: tabs.right; leftMargin: 18; right: parent.right; verticalCenter: tabs.verticalCenter } font.pixelSize: 15; color: Theme.muted
            text: page.keySet === 0 ? "A car needs other keys than your feet, so each has its own set." : "In the game, " + page.keyFor(page.keySet === 2 ? "flying_keys" : "driving_keys") + " turns these on and off." + (RentPad.gtaKeys ? " Getting out turns them off too." : "") }
    }
    Repeater {
        model: ["Switch", "Move", "Triggers", "Buttons", "D-pad", "Look"]
        Column {
            id: group
            required property string modelData
            required property int index
            width: parent.width
            spacing: 10
            topPadding: 14
            Txt { heading: true; font.pixelSize: 30; text: ({ Switch: "Change keys, move both sticks", Move: ["Move", "Steer", "Fly"][page.keySet], Triggers: "Triggers and stick presses", Look: "Look with the keyboard" })[group.modelData] || group.modelData }
            Grid {
                width: parent.width
                columns: width > 700 ? 2 : 1
                columnSpacing: 12; rowSpacing: 10
                Repeater {
                    model: page.shown.filter((k) => k.group === group.modelData)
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
                        PadCap { x: 14; anchors.verticalCenter: parent.verticalCenter; pad: key.modelData.pad }
                        Txt { anchors { left: parent.left; leftMargin: key.modelData.pad ? 92 : 20; right: caps.left; rightMargin: 10; verticalCenter: parent.verticalCenter } font.pixelSize: 15; lineHeight: 0.95; text: key.modelData.label }
                        Row {
                            id: caps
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
                            onClicked: (e) => key.waiting ? page.done(RentPad.bindMouse(page.keySet, key.modelData.action, e.button)) : page.begin(key.modelData.action)
                        }
                    }
                }
            }
        }
    }
    Setting { name: "Always the same"; about: "F1 menu  ·  F2 show the keys  ·  F8 free the mouse  ·  F9 slower aim  ·  F10 faster aim  ·  F11 full screen"; Btn { size: 15; text: "Put my keys back"; onClicked: { RentPad.resetKeys(); page.note = "Your keys are back to how they came."; } } }
}
