import QtQuick
import "."

FocusScope {
    id: slide
    property real from: 0
    property real to: 1
    property real value: 0
    property real step: (to - from) / 20
    property string label
    signal moved(real value)
    readonly property real ratio: Math.max(0, Math.min(1, (value - from) / (to - from)))
    implicitWidth: 240
    implicitHeight: 30
    activeFocusOnTab: true
    Accessible.role: Accessible.Slider
    Accessible.name: label
    Keys.onLeftPressed: moved(Math.max(from, value - step))
    Keys.onRightPressed: moved(Math.min(to, value + step))
    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: 6; radius: 3
        color: Theme.panelHigh
        Rectangle {
            width: Math.max(6, parent.width * slide.ratio); height: 6; radius: 3
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.orange }
                GradientStop { position: 1; color: Theme.pink }
            }
        }
    }
    Rectangle {
        width: 20; height: 20; radius: 10
        anchors.verticalCenter: parent.verticalCenter
        x: (slide.width - width) * slide.ratio
        color: "white"
        border.width: slide.activeFocus ? 3 : 0
        border.color: Theme.pink
        scale: drag.pressed ? 1.2 : 1
        Behavior on scale { NumberAnimation { duration: Theme.quick } }
    }
    MouseArea {
        id: drag
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function set(px) { slide.moved(slide.from + (slide.to - slide.from) * Math.max(0, Math.min(1, (px - 10) / (width - 20)))); }
        onPressed: (e) => { slide.forceActiveFocus(Qt.MouseFocusReason); set(e.x); }
        onPositionChanged: (e) => set(e.x)
    }
}
