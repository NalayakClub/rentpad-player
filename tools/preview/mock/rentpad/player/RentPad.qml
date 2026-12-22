pragma Singleton
import QtQuick
QtObject {
    property var calls: []
    property bool hasBooking: false
    property string bookingId
    property string game
    property string host
    property string timeRange
    property string phase: "none"
    property int secondsToStart: 0
    property int secondsLeft: 0
    property double progress: 0
    property bool reduceMotion: false
    property double sensitivity: 0.12
    property bool invertY: false
    property bool mouseLook: true
    property bool waitingForSignIn: false
    readonly property string version: "0.1.0"
    property QtObject check: QtObject {
        property bool running: false
        property bool finished: false
        property bool due: false
        property bool needsRestart: false
        property string verdict: ""
        property var graphics: ({ status: "wait", text: "", help: "" })
        property var video: ({ status: "wait", text: "", help: "" })
        property var internet: ({ status: "wait", text: "", help: "" })
        function start() { calls.push("check"); running = true; finished = false; }
        function cancel() { if (running) calls.push("cancelCheck"); running = false; }
        function skip() { cancel(); due = false; verdict = "skipped"; }
    }
    function restartApp() { calls.push("restart"); }
    property var keys: [
        ["ls_up", "Move forward", "Move", ["W"]], ["ls_down", "Move back", "Move", ["S"]], ["ls_left", "Move left", "Move", ["A"]], ["ls_right", "Move right", "Move", ["D"]],
        ["l3", "Sprint (L3)", "Move", ["Shift"]], ["walk", "Walk slowly", "Move", ["Caps Lock"]],
        ["rs_up", "Look up", "Look", ["I"]], ["rs_down", "Look down", "Look", ["K"]], ["rs_left", "Look left", "Look", ["J"]], ["rs_right", "Look right", "Look", ["L"]],
        ["r2", "R2", "Triggers", ["Left click"]], ["l2", "L2", "Triggers", ["Right click"]], ["r1", "R1", "Triggers", ["E"]], ["l1", "L1", "Triggers", ["Q"]], ["r3", "R3", "Triggers", ["Middle click"]],
        ["cross", "Cross", "Buttons", ["Space"]], ["circle", "Circle", "Buttons", ["C"]], ["square", "Square", "Buttons", ["R"]], ["triangle", "Triangle", "Buttons", ["F"]],
        ["options", "Options", "Buttons", ["Esc"]], ["create", "Create", "Buttons", ["M"]], ["touchpad", "Touchpad press", "Buttons", ["Tab"]], ["ps", "PS button", "Buttons", ["Home"]],
        ["dpad_up", "D-pad up", "D-pad", ["Up", "1"]], ["dpad_down", "D-pad down", "D-pad", ["Down", "3"]], ["dpad_left", "D-pad left", "D-pad", ["Left", "4"]], ["dpad_right", "D-pad right", "D-pad", ["Right", "2"]]
    ].map((k) => ({ action: k[0], label: k[1], group: k[2], inputs: k[3] }))
    signal tick()
    signal minutesLeft(int minutes)
    signal timeUp()
    signal bookingChanged()
    signal linkReceived()
    signal signInAddressFound(string address)
    signal signInDismissed()
    signal signInFailed()
    property bool ownWindow: true
    function openSignIn(url) { calls.push("window " + url); return ownWindow; }
    function closeSignIn() { calls.push("closeWindow"); }
    function waitForSignIn() { calls.push("wait"); }
    function stopWaitingForSignIn() { calls.push("stopWait"); }
    function clipboardText() { return ""; }
    function bindKey(a, k) { calls.push("bind " + a + " " + k); return ""; }
    function bindMouse(a, b) { calls.push("mouse " + a + " " + b); return ""; }
    function resetKeys() { calls.push("reset"); }
    function clearBooking() { hasBooking = false; phase = "none"; }
    function openSessionRoom() { calls.push("room"); }
    function openSite(p) { calls.push("site " + p); }
}
