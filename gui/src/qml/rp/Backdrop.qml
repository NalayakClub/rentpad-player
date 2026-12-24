import QtQuick
import "."

// Soft light and a few play marks floating up behind the menus. Every moving frame repaints the
// whole window, so the big lights are drawn once and kept, and only the small marks move.
Rectangle {
    id: back
    property real energy: 0.0      // 0 calm, 1 while connecting
    property bool running: Theme.motion && visible
    color: Theme.bg
    clip: true

    Behavior on energy { enabled: Theme.motion; NumberAnimation { duration: 900; easing.type: Easing.InOutQuad } }

    component Glow: Image {
        property real atX
        property real atY
        width: Math.max(back.width, back.height) * 0.95
        height: width
        x: back.width * atX - width / 2
        y: back.height * atY - height / 2
    }
    Item {
        anchors.fill: parent
        layer.enabled: width > 0 && height > 0
        layer.smooth: true
        // Nothing in it has an edge, so half the size looks the same
        layer.textureSize: Qt.size(Math.ceil(width / 2), Math.ceil(height / 2))
        Rectangle { anchors.fill: parent; color: Theme.bg }
        Glow { source: "qrc:/rentpad/glow-purple.png"; atX: 0.18; atY: 0.80; opacity: 0.42 }
        Glow { source: "qrc:/rentpad/glow-pink.png"; atX: 0.76; atY: 0.46; opacity: 0.34 + 0.22 * back.energy }
        Glow { source: "qrc:/rentpad/glow-orange.png"; atX: 0.97; atY: 0.93; opacity: 0.22 + 0.16 * back.energy }
    }

    Repeater {
        model: 12
        Image {
            id: mote
            required property int index
            readonly property real seed: (index * 0.618) % 1
            property real run: 0
            readonly property real t: (run + index * 0.29 + 0.1) % 1
            width: 10 + seed * 22
            height: width
            sourceSize: Qt.size(64, 64)
            source: "qrc:/rentpad/mote-" + ["orange", "pink", "purple"][index % 3] + (index % 2 ? "-solid.svg" : "-hollow.svg")
            x: back.width * ((index * 0.377 + 0.07) % 1) + Math.sin((t + seed) * Math.PI * 2) * 26
            y: back.height * (1.08 - 1.2 * t)
            rotation: (seed - 0.5) * 60 + t * 90
            opacity: Math.sin(t * Math.PI) * (0.2 + 0.2 * back.energy)
            NumberAnimation on run {
                running: back.running
                paused: back.running && Theme.resting
                loops: Animation.Infinite
                from: 0; to: 1
                duration: 19000 + mote.seed * 16000
            }
        }
    }
}
