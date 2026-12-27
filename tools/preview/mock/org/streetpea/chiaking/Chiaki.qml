pragma Singleton
import QtQuick
QtObject {
    id: chiaki
    enum PsnConnectState { NotStarted, WaitingForInternet, InitiatingConnection, LinkingConsole, RegisteringConsole, RegistrationFinished, DataConnectionStart, DataConnectionFinished, ConnectFailed, ConnectFailedStart, ConnectFailedConsoleUnreachable }
    property var calls: []
    function log(...a) { calls.push(a.join(" ")); }
    property int connectState: 0
    property var hosts: []
    property var controllers: []
    property var session: null
    property bool autoConnect: false
    property QtObject window: QtObject {
        property int runtimeRendererBackend: 0
        property bool hasVideo: false
        property bool keepVideo: false
        property bool loadingTransitionComplete: false
        property bool mouseCaptured: false
        property int videoMode: 0
        property int grabs: 0
        property int x: 0
        property int y: 0
        signal menuRequested()
        signal keysRequested()
        function grabInput() { grabs++; }
        function releaseInput() { grabs = Math.max(0, grabs - 1); }
        function setOverlayInteractionActive(v) {}
        function requestOverlayUpdate() {}
        function setStatsOverlayActive(v) {}
        function noteLoadingTransitionComplete() {}
        function toggleFullscreen() { chiaki.log("fullscreen"); }
    }
    property QtObject settings: QtObject {
        property string psnRefreshToken: ""
        property string psnAuthToken: ""
        property string psnAuthTokenExpiry: ""
        property string psnAccountId: ""
        property bool remotePlayAsk: true
        property bool keyboardEnabled: true
        property bool showStreamStats: false
        property bool startMicUnmuted: false
        property int audioVideoDisabled: 0
        property int audioVolume: 128
        property int resolutionRemotePS5: 3
        property int resolutionLocalPS5: 4
        property int bitrateRemotePS5: 0
        property int windowType: 3
    }
    signal sessionError(string title, string text)
    signal sessionPinDialogRequested()
    signal sessionStopDialogRequested()
    signal wakeupStartInitiated()
    signal wakeupStartFailed()
    signal showPsnView()
    signal psnCredsExpired()
    signal error(string title, string text)
    signal registDialogRequested(string host, bool ps5, string duid)
    function refreshPsnToken() { log("refresh"); }
    function connectToHost(i, n) { log("connect", i, n); }
    property var registered: null
    function registerHost(host, id, pin, cpin, broadcast, target, cb) { log("register", host, pin, cpin, broadcast, target); registered = cb; return true; }
    function autoRegister() { log("autoRegister"); }
    function stopSession(sleep) { log("stop", sleep); session = null; }
    function psnCancel(t) { log("cancel"); }
    function enterPin(p) { log("pin", p); }
    function psnLoginUrl() { return "https://example.test/login"; }
    function openPsnLink() { log("openPsnLink"); return ""; }
    function checkPsnRedirectURL(u) { return String(u).startsWith("https://example.test/redirect"); }
    function initPsnAuth(u, cb) { log("auth"); }
    function sessionGoHome() { log("goHome"); }
}
