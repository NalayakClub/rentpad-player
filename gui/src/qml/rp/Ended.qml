import QtQuick
import rentpad.player
import "."

// Your time is over.
FocusScope {
    id: page
    Component.onCompleted: RentPad.sessionOver()
    Backdrop { anchors.fill: parent; energy: 0.4 }
    Logo { x: 36; y: 26; size: 34 }
    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - 120, 720)
        spacing: 20
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 190; height: 190
            Image { anchors.centerIn: parent; width: 420; height: 420; source: "qrc:/rentpad/glow-orange.png"; opacity: 0.6 }
            Repeater {
                model: 8
                Mark {
                    id: spark
                    required property int index
                    readonly property real angle: index / 8 * Math.PI * 2
                    property real t: Theme.motion ? 0 : 1
                    width: 16; height: 16
                    tint: [Theme.orange, Theme.pink, Theme.purple][index % 3]
                    x: 87 + Math.cos(angle) * (30 + 78 * t)
                    y: 87 + Math.sin(angle) * (30 + 78 * t)
                    rotation: index * 45
                    opacity: Math.min(1, t * 1.4)
                    NumberAnimation on t { running: Theme.motion; from: 0; to: 1; duration: 1100; easing.type: Easing.OutBack }
                }
            }
            Image { id: logo; anchors.centerIn: parent; width: 121; height: 110; sourceSize: Qt.size(242, 220); source: "qrc:/rentpad/mark.svg"
                NumberAnimation on scale { running: Theme.motion; from: 0.5; to: 1; duration: 700; easing.type: Easing.OutBack } }
        }
        Rise { order: 1; width: parent.width; height: a.height
            Txt { id: a; width: parent.width; horizontalAlignment: Text.AlignHCenter; heading: true; font.pixelSize: 68; text: "That’s your time" } }
        Rise { order: 2; width: parent.width; height: b.height
            Txt { id: b; width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 19; lineHeight: 1.25; color: Theme.muted
                text: "Hope " + (RentPad.game || "the game") + " was fun. " + (RentPad.leftSaved ? "Your host can see that you’re done and will remove your user from the PS5."
                    : "Finish on RentPad so your host knows you’re done and can remove your user from the PS5.") } }
        Rise { order: 3; width: buttons.width; height: buttons.height; anchors.horizontalCenter: parent.horizontalCenter
            Row {
                id: buttons
                spacing: 12
                Btn { kind: "solid"; size: 19; focus: true; text: RentPad.leftSaved ? "Back to RentPad" : "Finish on RentPad"; onClicked: { RentPad.openSessionRoom(); RentPad.clearBooking(); root.showMainView(); } }
                Btn { size: 19; text: "Book more time"; onClicked: RentPad.openSite("/browse") }
            }
        }
        Btn { anchors.horizontalCenter: parent.horizontalCenter; kind: "bare"; size: 16; text: "Close"; onClicked: { RentPad.clearBooking(); root.showMainView(); } }
    }
}
