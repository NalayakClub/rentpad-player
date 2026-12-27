pragma Singleton
import "Keys.js" as Keys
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
    property bool lightPc: false
    property bool resting: false
    property bool startPending: false
    property bool inGame: false
    property string bookedPs5
    property string bookedHost
    property var playedPs5s: ({})
    property var hiddenPs5s: []
    function hidePs5(name) { calls.push("hide " + name); hiddenPs5s = hiddenPs5s.concat([name]); }
    function showHiddenPs5s() { calls.push("show"); hiddenPs5s = []; }
    property bool leftSaved: false
    function playingOn(name) { calls.push("playing " + name); }
    function sessionOver() { calls.push("over"); }
    signal otherBookingIgnored()
    signal bookingOpened()
    property bool linked: false
    property bool linking: false
    property string accountName
    property string accountProblem
    property var bookings: []
    function connectAccount() { calls.push("link"); linking = true; }
    function disconnectAccount() { calls.push("unlink"); linked = false; linking = false; bookings = []; }
    function refreshBookings() { calls.push("bookings"); }
    function openBooking(id) { calls.push("open " + id); }
    property double lookSpeed: 1
    property double aimSpeed: 0.7
    function refreshKeys() { calls.push("refresh"); }
    property QtObject hints: QtObject {
        property bool wanted: true
        property bool active: false
        property var prompts: []
        property double pictureShape: 16 / 9
    }
    property bool invertY: false
    property bool mouseLook: true
    property bool autoKeys: true
    property bool flyWithMouse: true
    property bool waitingForSignIn: false
    readonly property string version: "0.3.0"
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
    property bool gtaKeys: true
    property var keys: Keys.make(gtaKeys)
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
    function bindKey(s, a, k) { calls.push("bind " + s + " " + a + " " + k); return ""; }
    function bindMouse(s, a, b) { calls.push("mouse " + a + " " + b); return ""; }
    function resetKeys() { calls.push("reset"); }
    function clearBooking() { hasBooking = false; phase = "none"; }
    function openSessionRoom() { calls.push("room"); }
    function openSite(p) { calls.push("site " + p); }
}
