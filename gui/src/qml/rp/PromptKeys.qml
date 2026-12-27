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

    // Asking the app for its keys makes the whole list again, so it's done once
    readonly property var firstKeys: { const out = {}; for (const e of RentPad.keys) if (e.set === keySet && e.inputs.length) out[e.action] = e.inputs[0]; return out; }
    function first(action) { return firstKeys[action] || ""; }
    function four(side) {
        const all = ["_up", "_left", "_down", "_right"].map((d) => first(side + d));
        return all.every((k) => k.length === 1) ? all.join("") : "";
    }
    function keyFor(button) {
        if (button === "r" && Chiaki.window.mouseCaptured) return "Mouse";
        if (button === "l" || button === "r") return four(button + "s");
        return ({ "Caps Lock": "Caps", "Backspace": "Bksp", "Page Up": "PgUp", "Page Down": "PgDn", "Insert": "Ins", "Delete": "Del" })[first(button)] || first(button);
    }

    // The caps stay and only move or change their letter: making new ones each time takes longer than the game has
    readonly property var prompts: RentPad.hints.prompts
    readonly property var nothing: ({ button: "", x: 0, y: 0, size: 0 })
    property int caps: 0
    onPromptsChanged: if (prompts.length > caps) caps = prompts.length

    Repeater {
        model: keysOver.caps
        Rectangle {
            id: cap
            required property int index
            readonly property var spot: keysOver.prompts[index] || keysOver.nothing
            readonly property string key: spot.button === "" ? "" : keysOver.keyFor(spot.button)
            readonly property bool mouse: /click$|^Mouse$/.test(key)
            readonly property double tall: Math.max(20, spot.size * keysOver.pictureH * 1.16)
            visible: key !== ""
            height: Math.round(tall)
            width: Math.round(mouse ? tall : Math.max(tall, label.implicitWidth + tall * 0.44))
            x: Math.round((keysOver.width - keysOver.pictureW) / 2 + spot.x * keysOver.pictureW - width / 2)
            y: Math.round((keysOver.height - keysOver.pictureH) / 2 + spot.y * keysOver.pictureH - height / 2)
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
