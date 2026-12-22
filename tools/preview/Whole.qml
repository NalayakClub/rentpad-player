import QtQuick
import QtQuick.Window
import org.streetpea.chiaking
import rentpad.player

// The whole app, for screens that need the real main window.
Item {
    width: 1240; height: 780
    property alias app: loader.item
    Loader { id: loader; anchors.fill: parent; source: "qrc:/Main.qml" }
    function set(json) {}
    function advanced() { app.showSettingsDialog(); }
    function toast() { Chiaki.error("Couldn’t reach PlayStation", "Check your internet connection and try again."); }
    function wake() { Chiaki.wakeupStartInitiated(); }
}
