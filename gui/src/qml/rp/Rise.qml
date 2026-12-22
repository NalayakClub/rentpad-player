import QtQuick
import "."

// Entrance: the content slides up and fades in, each block a beat after the last.
Item {
    id: rise
    default property alias content: holder.data
    property int order: 0
    property bool shown: false
    implicitWidth: holder.childrenRect.width
    implicitHeight: holder.childrenRect.height
    Item {
        id: holder
        width: rise.width
        height: rise.height
        opacity: rise.shown ? 1 : 0
        y: rise.shown ? 0 : 26
        Behavior on opacity { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
    }
    Timer { interval: Theme.motion ? 60 + rise.order * 90 : 1; running: true; onTriggered: rise.shown = true }
}
