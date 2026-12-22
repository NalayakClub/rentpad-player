import QtQuick
import "."

// The 4-digit code a PS5 user can have.
FocusScope {
    id: card
    signal entered(string pin)
    signal cancelled()
    onVisibleChanged: if (visible) { field.text = ""; field.forceActiveFocus(); }
    Rectangle { anchors.fill: parent; color: "#b30a0812" }
    MouseArea { anchors.fill: parent; hoverEnabled: true }
    Rectangle {
        anchors.centerIn: parent
        width: 460; height: inside.height + 64
        radius: 30
        color: Theme.panel
        border.color: Theme.line
        Column {
            id: inside
            anchors.centerIn: parent
            width: parent.width - 64
            spacing: 16
            Txt { width: parent.width; heading: true; font.pixelSize: 36; text: "Enter the PS5 passcode" }
            Txt { width: parent.width; color: Theme.muted; text: "Your user on this PS5 has a 4-digit passcode. Ask your host if you don’t know it." }
            Row {
                spacing: 12
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        width: 66; height: 76; radius: 18
                        color: Theme.panelHigh
                        border.width: 2
                        border.color: field.text.length === index ? Theme.pink : Theme.line
                        Txt { anchors.centerIn: parent; heading: true; font.pixelSize: 40; text: field.text.charAt(parent.index) }
                    }
                }
            }
            TextInput {
                id: field
                width: 1; height: 1; opacity: 0
                focus: true
                maximumLength: 4
                inputMethodHints: Qt.ImhDigitsOnly
                validator: RegularExpressionValidator { regularExpression: /[0-9]{4}/ }
                onAccepted: card.entered(text)
                Keys.onEscapePressed: card.cancelled()
                Accessible.name: "PS5 passcode"
            }
            Row {
                spacing: 10
                Btn { kind: "solid"; text: "Continue"; enabled: field.acceptableInput; onClicked: card.entered(field.text) }
                Btn { text: "Cancel"; onClicked: card.cancelled() }
            }
        }
    }
}
