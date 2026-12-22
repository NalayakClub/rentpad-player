import QtQuick
import org.streetpea.chiaking
import rentpad.player
import "."

// The panel that slides in over the game with F1.
FocusScope {
    id: menu
    property bool leaving: false
    property bool active: false
    readonly property bool tight: height < 900     // small windows: everything still has to fit
    readonly property real edge: tight ? 22 : 34
    signal closed()
    signal leaveChosen()
    signal controlsChosen()
    onActiveChanged: if (active) (leaving ? stay : resume).forceActiveFocus()
    onLeavingChanged: if (active) (leaving ? stay : resume).forceActiveFocus()
    Keys.onEscapePressed: leaving ? leaving = false : closed()
    Keys.onPressed: (e) => { if (e.key === Qt.Key_F1 || (e.key === Qt.Key_O && e.modifiers & Qt.ControlModifier)) { e.accepted = true; closed(); } }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#fa1a1330" }
            GradientStop { position: 1; color: "#fa0d0a18" }
        }
        MouseArea { anchors.fill: parent }
        Rectangle { anchors.right: parent.right; width: 3; height: parent.height
            gradient: Gradient { GradientStop { position: 0; color: Theme.orange } GradientStop { position: 0.5; color: Theme.pink } GradientStop { position: 1; color: Theme.purple } } }
    }

    component Line: Item {
        property string name
        default property alias control: box.data
        width: parent ? parent.width : 0
        height: Math.max(menu.tight ? 36 : 44, box.childrenRect.height)
        Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 16; text: parent.name; wrapMode: Text.NoWrap }
        Item { id: box; anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: childrenRect.width; height: childrenRect.height }
    }

    Flickable {
        visible: !menu.leaving
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: leave.top; topMargin: menu.edge - 4; bottomMargin: 10 }
        contentHeight: rows.height + 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds
    Column {
        id: rows
        x: menu.edge; y: 4
        width: parent.width - 2 * menu.edge
        spacing: menu.tight ? 5 : 14
        Txt { font.pixelSize: 15; color: Theme.muted; text: RentPad.hasBooking ? (RentPad.game || "Your session") : "Playing on " + (root.lastConsole || "PS5"); width: parent.width; elide: Text.ElideRight; maximumLineCount: 1 }
        Txt { visible: RentPad.hasBooking; heading: true; font.pixelSize: menu.tight ? 50 : 76; font.features: ({ "tnum": 1 }); lineHeight: 0.9; color: RentPad.secondsLeft <= 600 ? Theme.amber : Theme.ink; text: Theme.clock(RentPad.secondsLeft) }
        Rectangle {
            visible: RentPad.hasBooking
            width: parent.width; height: 6; radius: 3; color: Theme.panelHigh
            Rectangle { height: 6; radius: 3; width: Math.max(6, parent.width * (1 - RentPad.progress)); color: RentPad.secondsLeft <= 600 ? Theme.amber : Theme.pink }
        }
        Item { width: 1; height: 4 }
        Btn { id: resume; width: parent.width; kind: "solid"; size: 19; focus: true; text: "Back to the game"; onClicked: menu.closed() }
        Item { width: 1; height: 2 }
        Line { name: "Volume"; Slide { width: 210; label: "Volume"; from: 0; to: 128; step: 8; value: Chiaki.settings.audioVolume; onMoved: (v) => Chiaki.settings.audioVolume = Math.round(v) } }
        Line { name: "Your mic"; Switch { label: "Your mic"; enabled: Chiaki.session ? Chiaki.session.connected : false; checked: Chiaki.session ? !Chiaki.session.muted : false; onToggled: Chiaki.session.muted = !Chiaki.session.muted } }
        Line { name: "Picture"; Pick { value: Chiaki.window.videoMode; options: [{ value: ChiakiWindow.VideoMode.Normal, label: "Fit" }, { value: ChiakiWindow.VideoMode.Zoom, label: "Fill" }, { value: ChiakiWindow.VideoMode.Stretch, label: "Stretch" }]; onPicked: (v) => Chiaki.window.videoMode = v } }
        Line { name: "Look speed"; visible: !Chiaki.controllers.length; Slide { width: 210; label: "Look speed"; from: 0.2; to: 3; step: 0.1; value: RentPad.lookSpeed; onMoved: (v) => RentPad.lookSpeed = v } }
        Line { name: "Aim speed"; visible: !Chiaki.controllers.length; Slide { width: 210; label: "Aim speed"; from: 0.2; to: 1.5; step: 0.05; value: RentPad.aimSpeed; onMoved: (v) => RentPad.aimSpeed = v } }
        Line { name: "Look with the mouse"; visible: !Chiaki.controllers.length; Switch { label: "Look with the mouse"; checked: RentPad.mouseLook; onToggled: (v) => RentPad.mouseLook = v } }
        Line { name: "Keys"; visible: !Chiaki.controllers.length && Chiaki.session !== null
            Pick { scale: menu.tight ? 0.86 : 1; transformOrigin: Item.Right; value: Chiaki.session ? Chiaki.session.keySet : 0; onPicked: (v) => Chiaki.session.keySet = v
                options: RentPad.gtaKeys ? [{ value: 0, label: "Walk" }, { value: 1, label: "Drive" }, { value: 2, label: "Fly" }] : [{ value: 0, label: "Walk" }, { value: 1, label: "Drive" }] } }
        Line { name: "Keyboard controls"; Btn { size: menu.tight ? 13 : 15; text: "See and change"; onClicked: menu.controlsChosen() } }
        Line { name: "Full screen"; Btn { size: menu.tight ? 13 : 15; text: "Switch  ·  F11"; onClicked: Chiaki.window.toggleFullscreen() } }
        Line { name: "Connection details"; Switch { label: "Connection details"; checked: Chiaki.settings.showStreamStats; onToggled: (v) => Chiaki.settings.showStreamStats = v } }
        Txt { width: parent.width; font.pixelSize: 14; color: loss > 0.03 ? Theme.amber : Theme.faint
            readonly property real loss: Chiaki.session && isFinite(Chiaki.session.averagePacketLoss) ? Chiaki.session.averagePacketLoss : 0
            text: !Chiaki.session ? "" : loss > 0.03 ? "Your connection is dropping data. Moving closer to the Wi-Fi or using a cable helps." : "Connection is good, " + Chiaki.session.measuredBitrate.toFixed(0) + " Mbps" }
    }
    }
    Btn { id: leave; visible: !menu.leaving; anchors { left: parent.left; bottom: parent.bottom; margins: menu.edge } danger: true; size: menu.tight ? 14 : 16; text: "Leave the game"; onClicked: menu.leaving = true }

    Column {
        visible: menu.leaving
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 34 }
        spacing: 18
        Txt { width: parent.width; heading: true; font.pixelSize: 50; lineHeight: 0.92; text: "Leave the game?" }
        Txt { width: parent.width; font.pixelSize: 17; lineHeight: 1.25; color: Theme.muted
            text: "Save first if your game needs it. The PS5 stays on" + (RentPad.phase === "live" ? ", and you can come back until your time ends (" + Theme.clock(RentPad.secondsLeft) + " left)." : ".") }
        Btn { id: stay; width: parent.width; kind: "solid"; size: 19; text: "Keep playing"; onClicked: menu.closed() }
        Btn { width: parent.width; danger: true; size: 19; text: "Leave"; onClicked: menu.leaveChosen() }
    }
}
