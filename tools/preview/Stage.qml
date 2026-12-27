import QtQuick
import org.streetpea.chiaking
import rentpad.player
import "qrc:/rp" as RP

// Stands in for Main.qml so one screen can be shown by itself.
Item {
    id: root
    property string lastConsole: "PS5-Home"
    property var calls: []
    property string screen
    property var connectingPage: null
    property bool overGame: false
    function showMainView() { calls.push("main"); }
    function showPSNTokenDialog(u, e) { calls.push("signin"); }
    function showControls() { calls.push("controls"); }
    function showBookings() { calls.push("bookings"); }
    function showPlayerSettings() { calls.push("settings"); }
    function showSettingsDialog() { calls.push("advanced"); }
    function showPcCheck() { calls.push("check"); }
    function closeDialog() { calls.push("close"); }
    function playOn(n) { calls.push("play " + n); }
    function continueAutoPlay() { calls.push("continue"); }
    function cancelAutoPlay() {}
    // The arguments come as JSON text
    function set(json) { const [what, values] = JSON.parse(json); const o = { chiaki: Chiaki, window: Chiaki.window, settings: Chiaki.settings, rentpad: RentPad, check: RentPad.check, hints: RentPad.hints }[what]; for (const k in values) o[k] = values[k]; }
    function send(json) { const [what, name, args] = JSON.parse(json); ({ chiaki: Chiaki, window: Chiaki.window, rentpad: RentPad }[what])[name](...args); }
    function log() { return JSON.stringify([calls, Chiaki.calls, RentPad.calls, Chiaki.window.grabs]); }
    // A stand-in for the game picture
    Rectangle { anchors.fill: parent; visible: root.overGame; gradient: Gradient { GradientStop { position: 0; color: "#5b87a8" } GradientStop { position: 0.55; color: "#c9a77a" } GradientStop { position: 0.56; color: "#4d5a3a" } GradientStop { position: 1; color: "#23301f" } } }
    Loader { id: loader; anchors.fill: parent; focus: true; source: root.screen ? "qrc:/rp/" + root.screen + ".qml" : "" }
    property alias item: loader.item
}
