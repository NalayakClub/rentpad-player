import QtQuick
import org.streetpea.chiaking
import rentpad.player
import "."

// Puts the player's own key over every controller button the game shows, so "press △" reads "press F".
Item {
    id: keysOver
    property int keySet: 0
    readonly property double shape: RentPad.hints.pictureShape
    readonly property int mode: Chiaki.window.videoMode
    // The part of the window the picture covers
    readonly property bool wide: width / Math.max(1, height) > shape
    readonly property double pictureW: mode === ChiakiWindow.VideoMode.Stretch ? width : wide === (mode === ChiakiWindow.VideoMode.Zoom) ? width : height * shape
    readonly property double pictureH: mode === ChiakiWindow.VideoMode.Stretch ? height : wide === (mode === ChiakiWindow.VideoMode.Zoom) ? width / shape : height

    function first(action) { const k = RentPad.keys.find((e) => e.set === keySet && e.action === action); return k && k.inputs.length ? k.inputs[0] : ""; }
    function four(side) {
        const all = ["_up", "_left", "_down", "_right"].map((d) => first(side + d));
        return all.every((k) => k.length === 1) ? all.join("") : "";
    }
    function keyFor(button) {
        if (button === "r" && Chiaki.window.mouseCaptured) return "Mouse";
        if (button === "l" || button === "r") return four(button + "s");
        return ({ "Caps Lock": "Caps", "Backspace": "Bksp", "Page Up": "PgUp", "Page Down": "PgDn", "Insert": "Ins", "Delete": "Del" })[first(button)] || first(button);
    }

    Repeater {
        model: RentPad.hints.prompts
        Rectangle {
            id: cap
            required property var modelData
            readonly property string key: keysOver.keyFor(modelData.button)
            readonly property bool mouse: /click$|^Mouse$/.test(key)
            readonly property double tall: Math.max(20, modelData.size * keysOver.pictureH * 1.16)
            visible: key !== ""
            height: Math.round(tall)
            width: Math.round(mouse ? tall : Math.max(tall, label.implicitWidth + tall * 0.44))
            x: Math.round((keysOver.width - keysOver.pictureW) / 2 + modelData.x * keysOver.pictureW - width / 2)
            y: Math.round((keysOver.height - keysOver.pictureH) / 2 + modelData.y * keysOver.pictureH - height / 2)
            radius: tall * 0.26
            color: Theme.pink
            border.width: Math.max(1, Math.round(tall * 0.06))
            border.color: "#1a0612"
            Txt { id: label; anchors.centerIn: parent; visible: !cap.mouse; text: cap.mouse ? "" : cap.key; wrapMode: Text.NoWrap; font.pixelSize: cap.tall * 0.56; font.weight: Font.Bold; color: "#1a0612" }
            // A little mouse with the button to press filled in
            Rectangle {
                id: body
                visible: cap.mouse
                anchors.centerIn: parent
                width: cap.tall * 0.46; height: cap.tall * 0.68
                radius: width / 2
                color: "transparent"
                border.width: Math.max(1, Math.round(cap.tall * 0.06))
                border.color: "#1a0612"
                Rectangle {
                    visible: cap.key !== "Mouse"
                    y: body.border.width * 1.6
                    x: cap.key === "Left click" ? y : cap.key === "Right click" ? parent.width / 2 + 0.5 : (parent.width - width) / 2
                    width: cap.key === "Middle click" ? parent.width * 0.26 : parent.width / 2 - y - 0.5
                    height: parent.height * 0.36
                    radius: width * 0.45
                    color: "#1a0612"
                }
            }
        }
    }
}
