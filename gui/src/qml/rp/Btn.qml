import QtQuick
import "."

// kind: "solid" (one per screen), "soft" or "bare"
FocusScope {
    id: btn
    property string text
    property string kind: "soft"
    property int size: 17
    property bool danger: false
    signal clicked()

    implicitWidth: label.implicitWidth + (kind === "bare" ? 24 : 52)
    implicitHeight: size + (kind === "bare" ? 20 : 31)
    activeFocusOnTab: true
    opacity: enabled ? 1 : 0.45
    scale: area.pressed ? 0.965 : 1
    Behavior on scale { NumberAnimation { duration: Theme.quick; easing.type: Easing.OutBack } }
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: clicked()
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()

    Rectangle {
        id: face
        anchors.fill: parent
        radius: height / 2
        clip: true
        visible: btn.kind !== "bare" || area.containsMouse || btn.activeFocus
        color: btn.kind === "soft" ? (area.containsMouse ? Theme.panelHigh : "#cc17122a") : btn.kind === "bare" ? "#40211a3c" : Theme.pink
        border.width: btn.kind === "soft" ? 1 : 0
        border.color: btn.danger ? Theme.pink : area.containsMouse ? Theme.purple : Theme.line
        gradient: btn.kind === "solid" ? warm : null
        Behavior on color { ColorAnimation { duration: Theme.quick } }
        Gradient {
            id: warm
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.orange }
            GradientStop { position: 0.55; color: Theme.pink }
            GradientStop { position: 1; color: "#d94dff" }
        }
    }
    Rectangle {
        anchors { fill: parent; margins: -4 }
        radius: height / 2
        color: "transparent"
        border.width: 2
        border.color: Theme.ink
        visible: btn.activeFocus && area.keyboardFocus
    }
    Txt {
        id: label
        anchors.centerIn: parent
        text: btn.text
        wrapMode: Text.NoWrap
        font.pixelSize: btn.size
        font.weight: Font.Bold
        color: btn.kind === "solid" ? "#1a0612" : btn.danger ? "#ff8fb3" : btn.kind === "bare" && !area.containsMouse ? Theme.muted : Theme.ink
    }
    MouseArea {
        id: area
        property bool keyboardFocus: true
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: { keyboardFocus = false; btn.forceActiveFocus(Qt.MouseFocusReason); }
        onClicked: btn.clicked()
    }
    onActiveFocusChanged: if (!activeFocus) area.keyboardFocus = true
}
