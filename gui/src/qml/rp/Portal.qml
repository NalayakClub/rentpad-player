import QtQuick
import QtQuick.Shapes
import "."

// The big play button. It is always the next thing to do, and it shows what's going on:
// calm when waiting for you, spinning while busy, a filling ring once the session runs.
FocusScope {
    id: portal
    property string label
    property string note
    property bool busy: false
    property bool ready: true
    property real progress: -1       // 0..1 draws the time ring, -1 hides it
    property color accent: Theme.pink
    signal activated()

    implicitWidth: 380
    implicitHeight: 380
    activeFocusOnTab: ready
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: if (ready) activated()
    Keys.onReturnPressed: if (ready) activated()
    Keys.onSpacePressed: if (ready) activated()

    readonly property real unit: Math.min(width, height) / 380
    property bool animate: Theme.motion && visible
    readonly property bool still: Theme.resting && !busy
    property real lively: still ? 0 : 1
    Behavior on lively { NumberAnimation { duration: 700 } }

    Image {
        anchors.centerIn: parent
        width: parent.width * 1.75
        height: width
        source: "qrc:/rentpad/glow-pink.png"
        opacity: 0.45 + 0.35 * breathe.value + (hover.containsMouse ? 0.15 : 0)
        scale: 0.94 + 0.08 * breathe.value
        Behavior on opacity { NumberAnimation { duration: 90 } }
    }
    QtObject {
        id: breathe
        property real value: 0.4
        property SequentialAnimation beat: SequentialAnimation {
            running: portal.animate
            paused: running && portal.still
            loops: Animation.Infinite
            NumberAnimation { target: breathe; property: "value"; to: 1; duration: portal.busy ? 520 : 1500; easing.type: Easing.InOutSine }
            NumberAnimation { target: breathe; property: "value"; to: 0; duration: portal.busy ? 520 : 1500; easing.type: Easing.InOutSine }
        }
    }

    // Ripples leaving the button
    Repeater {
        model: 3
        Rectangle {
            id: ripple
            required property int index
            property real t: 0
            anchors.centerIn: parent
            width: (196 + 184 * t) * portal.unit
            height: width
            radius: width * (0.28 + 0.22 * t)
            color: "transparent"
            border.width: 2
            border.color: index === 1 ? Theme.orange : portal.accent
            opacity: portal.ready || portal.busy ? (1 - t) * 0.55 * portal.lively : 0
            SequentialAnimation on t {
                running: portal.animate
                paused: running && portal.still
                loops: Animation.Infinite
                PauseAnimation { duration: ripple.index * 900 }
                NumberAnimation { from: 0; to: 1; duration: 2700; easing.type: Easing.OutCubic }
                PauseAnimation { duration: (2 - ripple.index) * 900 }
            }
        }
    }

    // Two arcs circling the button
    Repeater {
        model: 2
        Shape {
            id: orbit
            required property int index
            anchors.centerIn: parent
            width: (index ? 300 : 340) * portal.unit
            height: width
            preferredRendererType: Shape.CurveRenderer
            opacity: portal.progress >= 0 && index === 0 ? 0 : portal.busy ? 0.95 : 0.4
            Behavior on opacity { NumberAnimation { duration: Theme.medium } }
            ShapePath {
                strokeColor: orbit.index ? Theme.purple : Theme.orange
                strokeWidth: orbit.index ? 2.5 : 3.5
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: orbit.width / 2; centerY: orbit.height / 2
                    radiusX: orbit.width / 2 - 4; radiusY: radiusX
                    startAngle: orbit.index ? 200 : 20
                    sweepAngle: portal.busy ? 118 : 62
                    Behavior on sweepAngle { NumberAnimation { duration: 700; easing.type: Easing.InOutQuad } }
                }
            }
            RotationAnimation on rotation {
                running: portal.animate
                paused: running && portal.still
                loops: Animation.Infinite
                from: orbit.index ? 360 : 0
                to: orbit.index ? 0 : 360
                duration: (orbit.index ? 11000 : 8000) / (portal.busy ? 4 : 1)
            }
        }
    }

    // Time ring
    Shape {
        anchors.centerIn: parent
        width: 344 * portal.unit
        height: width
        visible: portal.progress >= 0
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Theme.line; strokeWidth: 7; fillColor: "transparent"
            PathAngleArc { centerX: 172 * portal.unit; centerY: centerX; radiusX: 166 * portal.unit; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeColor: portal.accent; strokeWidth: 7; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: 172 * portal.unit; centerY: centerX; radiusX: 166 * portal.unit; radiusY: radiusX; startAngle: -90; sweepAngle: 360 * Math.max(0.002, 1 - portal.progress) }
        }
    }

    // The button itself: a rounded square, leaning towards the pointer
    Item {
        id: tile
        opacity: portal.ready || portal.busy ? 1 : 0.5
        Behavior on opacity { NumberAnimation { duration: Theme.medium } }
        anchors.centerIn: parent
        width: 190 * portal.unit
        height: width
        readonly property real leanX: hover.containsMouse && Theme.motion ? (hover.mouseX / hover.width - 0.5) : 0
        readonly property real leanY: hover.containsMouse && Theme.motion ? (hover.mouseY / hover.height - 0.5) : 0
        scale: hover.pressed ? 0.94 : hover.containsMouse && portal.ready ? 1.05 : 1
        Behavior on scale { NumberAnimation { duration: Theme.quick * 1.5; easing.type: Easing.OutBack } }
        transform: [
            Rotation { origin.x: tile.width / 2; origin.y: tile.height / 2; axis { x: 0; y: 1; z: 0 } angle: tile.leanX * 26; Behavior on angle { NumberAnimation { duration: 180 } } },
            Rotation { origin.x: tile.width / 2; origin.y: tile.height / 2; axis { x: 1; y: 0; z: 0 } angle: tile.leanY * -26; Behavior on angle { NumberAnimation { duration: 180 } } }
        ]
        Glaze { anchors.fill: parent; radius: 54 * portal.unit; upright: true; from: "#ff7a55"; to: "#d8246a" }
        Mark {
            blend: tile.opacity < 1
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: 3 * portal.unit
            width: 92 * portal.unit
            height: width
            scale: portal.busy ? 0.86 + 0.14 * breathe.value : 1
        }
        MouseArea {
            id: hover
            anchors.fill: parent
            hoverEnabled: true
            enabled: portal.ready
            cursorShape: portal.ready ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: { portal.forceActiveFocus(Qt.MouseFocusReason); portal.activated(); }
        }
    }

    Column {
        anchors { horizontalCenter: parent.horizontalCenter; top: tile.bottom; topMargin: 84 * portal.unit }
        width: parent.width + 60
        spacing: 2
        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; heading: true; font.pixelSize: 34; text: portal.label }
        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; color: Theme.muted; font.pixelSize: 16; text: portal.note; visible: text }
    }
}
