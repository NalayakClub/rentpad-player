import QtQuick
import "."

// Slow drifting light and a few play marks floating up, so no screen ever sits still.
Rectangle {
    id: back
    property real energy: 0.0      // 0 calm, 1 while connecting
    property bool running: Theme.motion && visible
    color: Theme.bg
    clip: true

    Behavior on energy { enabled: Theme.motion; NumberAnimation { duration: 900; easing.type: Easing.InOutQuad } }

    component Glow: Image {
        id: glow
        property real fromX
        property real toX
        property real fromY
        property real toY
        property int period: 16000
        property real drift: 0
        width: Math.max(back.width, back.height) * 0.95
        height: width
        smooth: true
        x: back.width * (fromX + (toX - fromX) * drift) - width / 2
        y: back.height * (fromY + (toY - fromY) * drift) - height / 2
        SequentialAnimation on drift {
            running: back.running
            loops: Animation.Infinite
            NumberAnimation { from: 0; to: 1; duration: glow.period; easing.type: Easing.InOutSine }
            NumberAnimation { from: 1; to: 0; duration: glow.period; easing.type: Easing.InOutSine }
        }
    }

    Glow { source: "qrc:/rentpad/glow-purple.png"; fromX: 0.05; toX: 0.32; fromY: 0.95; toY: 0.62; period: 17000; opacity: 0.42 }
    Glow { source: "qrc:/rentpad/glow-pink.png"; fromX: 0.86; toX: 0.66; fromY: 0.30; toY: 0.62; period: 13000; opacity: 0.34 + 0.22 * back.energy }
    Glow { source: "qrc:/rentpad/glow-orange.png"; fromX: 1.05; toX: 0.88; fromY: 1.05; toY: 0.80; period: 19000; opacity: 0.22 + 0.16 * back.energy }

    Repeater {
        model: 12
        Mark {
            blend: true
            id: mote
            required property int index
            readonly property real seed: (index * 0.618) % 1
            property real run: 0
            readonly property real t: (run + index * 0.29 + 0.1) % 1
            width: 10 + seed * 22
            height: width
            hollow: index % 2 === 0
            tint: index % 3 === 0 ? Theme.orange : index % 3 === 1 ? Theme.pink : Theme.purple
            x: back.width * ((index * 0.377 + 0.07) % 1) + Math.sin((t + seed) * Math.PI * 2) * 26
            y: back.height * (1.08 - 1.2 * t)
            rotation: (seed - 0.5) * 60 + t * 90
            opacity: Math.sin(t * Math.PI) * (0.2 + 0.2 * back.energy)
            NumberAnimation on run {
                running: back.running
                loops: Animation.Infinite
                from: 0; to: 1
                duration: 19000 + mote.seed * 16000
            }
        }
    }
}
