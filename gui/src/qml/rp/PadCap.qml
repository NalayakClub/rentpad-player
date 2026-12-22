import QtQuick
import "."

// A controller button the way the game draws it, so it can be matched with what's on screen.
// The shapes are drawn here because not every font has them.
Rectangle {
    id: cap
    property string pad
    readonly property bool dpad: ["up", "down", "left", "right"].includes(pad)
    readonly property bool shape: dpad || ["cross", "circle", "square", "triangle"].includes(pad)
    visible: pad !== ""
    implicitWidth: shape ? 30 : Math.max(30, label.implicitWidth + 16)
    implicitHeight: 30
    radius: dpad ? 8 : 15
    color: "transparent"
    border.width: 2
    border.color: Theme.muted
    Txt { id: label; anchors.centerIn: parent; visible: !cap.shape; text: cap.shape ? "" : cap.pad; wrapMode: Text.NoWrap; font.pixelSize: 13; font.weight: Font.Bold }
    Canvas {
        id: art
        anchors.centerIn: parent
        width: 28; height: 28
        scale: 0.5
        visible: cap.shape
        onPaint: {
            const c = getContext("2d");
            c.reset();
            c.lineWidth = 4; c.lineCap = "round"; c.lineJoin = "round"; c.strokeStyle = Theme.ink;
            const lines = {
                cross: [[5, 5, 23, 23], [23, 5, 5, 23]], square: [[5, 5, 23, 5, 23, 23, 5, 23, 5, 5]], triangle: [[14, 4, 25, 23, 3, 23, 14, 4]],
                up: [[14, 24, 14, 4], [5, 13, 14, 4, 23, 13]], down: [[14, 4, 14, 24], [5, 15, 14, 24, 23, 15]],
                left: [[24, 14, 4, 14], [13, 5, 4, 14, 13, 23]], right: [[4, 14, 24, 14], [15, 5, 24, 14, 15, 23]]
            }[cap.pad] || [];
            c.beginPath();
            if (cap.pad === "circle") c.arc(14, 14, 10, 0, 2 * Math.PI);
            for (const l of lines) { c.moveTo(l[0], l[1]); for (let i = 2; i < l.length; i += 2) c.lineTo(l[i], l[i + 1]); }
            c.stroke();
        }
        Connections { target: cap; function onPadChanged() { art.requestPaint(); } }
    }
}
