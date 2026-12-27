import QtQuick
import org.streetpea.chiaking
import rentpad.player
import "."

// Shown while the PS5 is being reached over the internet, and while a new PC is being paired.
FocusScope {
    id: page
    property bool cancelling: false
    property bool canCancel: false
    property bool pairing: false
    property string failure
    property string advice
    property bool askPin: false
    property int stage: 0
    readonly property var stages: pairing ? ["PlayStation Network", "Finding the PS5", "Pairing this PC", "Starting the game"] : ["PlayStation Network", "Finding the PS5", "Opening the line", "Starting the game"]
    readonly property var headlines: pairing ? ["Calling PlayStation…", "Finding the PS5…", "Pairing this PC, just this once…", "Paired. Starting your game…"] : ["Calling PlayStation…", "Finding the PS5…", "Opening a direct line…", "Almost there…"]

    function cancel() {
        if (failure) { root.showMainView(); return; }
        if (!canCancel || cancelling) return;
        cancelling = true;
        root.cancelAutoPlay();
        Chiaki.psnCancel(false);
    }
    function fail(title, tip) {
        if (cancelling) { root.showMainView(); return; }
        root.cancelAutoPlay();
        askPin = false;
        failure = title;
        advice = tip;
    }
    Keys.onEscapePressed: cancel()
    Component.onCompleted: { root.connectingPage = page; Chiaki.window.grabInput(); }
    Component.onDestruction: { if (root.connectingPage === page) root.connectingPage = null; Chiaki.window.releaseInput(); }

    Timer { interval: 1500; running: true; onTriggered: page.canCancel = true }
    // Registration is done: the same press on Play carries on into the game
    Timer { id: carryOn; interval: 1600; onTriggered: root.continueAutoPlay() }

    Connections {
        target: Chiaki
        function onConnectStateChanged() {
            switch (Chiaki.connectState) {
            case Chiaki.PsnConnectState.WaitingForInternet: page.stage = 0; break;
            case Chiaki.PsnConnectState.InitiatingConnection: page.stage = 1; break;
            case Chiaki.PsnConnectState.LinkingConsole: page.stage = 2; page.canCancel = false; break;
            case Chiaki.PsnConnectState.RegisteringConsole: page.pairing = true; page.stage = 2; break;
            case Chiaki.PsnConnectState.RegistrationFinished: page.pairing = true; page.stage = 3; carryOn.start(); break;
            case Chiaki.PsnConnectState.DataConnectionStart: page.stage = 2; page.canCancel = true; break;
            case Chiaki.PsnConnectState.DataConnectionFinished: page.stage = 3; page.canCancel = false; break;
            case Chiaki.PsnConnectState.ConnectFailed:
                page.fail("The connection dropped", "Try again. If it keeps happening, ask your host if the PS5 is on and online."); break;
            case Chiaki.PsnConnectState.ConnectFailedStart:
                page.fail("The PS5 didn’t answer", "Ask your host to check that it’s on, or in rest mode with Remote Play allowed."); break;
            case Chiaki.PsnConnectState.ConnectFailedConsoleUnreachable:
                page.fail("Your network blocked the line", "Some Wi-Fi and mobile networks don’t allow a direct connection. Try another network, like a phone hotspot."); break;
            }
        }
        function onSessionChanged() {
            if (!Chiaki.session && !page.failure && !carryOn.running && !page.pairing)
                root.showMainView();
        }
        function onSessionError(title, text) { page.fail("Couldn’t start the game", text); }
        function onSessionPinDialogRequested() { page.askPin = true; }
    }

    Backdrop { anchors.fill: parent; energy: page.failure ? 0 : 1 }
    Logo { x: 36; y: 26; size: 34 }

    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - 120, 980)
        spacing: 26
        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; heading: true; font.pixelSize: 56; text: page.failure || (page.cancelling ? "Stopping…" : page.headlines[page.stage]) }
        Txt { width: Math.min(parent.width, 620); anchors.horizontalCenter: parent.horizontalCenter; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 18; lineHeight: 1.2; color: Theme.muted
            text: page.failure ? page.advice : RentPad.hasBooking && RentPad.game ? RentPad.game + (RentPad.host ? " on " + RentPad.host + "’s PS5" : "") : root.lastConsole }
        Item { width: 1; height: 14 }
        SignalLine {
            width: parent.width
            reach: page.failure ? Math.max(0.3, [0.16, 0.42, 0.7, 0.96][page.stage]) : [0.16, 0.42, 0.7, 1][page.stage]
            broken: page.failure !== ""
            rightName: RentPad.host ? RentPad.host + "’s PS5" : root.lastConsole || "The PS5"
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 34
            visible: !page.failure
            Repeater {
                model: page.stages
                Row {
                    id: dot
                    required property string modelData
                    required property int index
                    spacing: 9
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: dot.index === page.stage ? 26 : 10; height: 10; radius: 5
                        color: dot.index < page.stage ? Theme.green : dot.index === page.stage ? Theme.pink : Theme.line
                        Behavior on width { NumberAnimation { duration: Theme.medium; easing.type: Easing.OutBack } }
                        Behavior on color { ColorAnimation { duration: Theme.medium } }
                    }
                    Txt { font.pixelSize: 15; wrapMode: Text.NoWrap; color: dot.index <= page.stage ? Theme.ink : Theme.faint; text: dot.modelData }
                }
            }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 12
            visible: page.failure !== ""
            Btn { kind: "solid"; size: 18; text: "Try again"; onClicked: root.playOn(root.lastConsole) }
            Btn { size: 18; text: "Back"; onClicked: root.showMainView() }
        }
    }
    Btn {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 34 }
        kind: "bare"; size: 16; text: "Cancel"; focus: true
        opacity: page.canCancel && !page.cancelling && !page.failure ? 1 : 0
        enabled: opacity === 1
        onClicked: page.cancel()
    }
    PinCard { anchors.fill: parent; visible: page.askPin; onEntered: (pin) => { page.askPin = false; Chiaki.enterPin(pin); } onCancelled: { page.askPin = false; page.cancelling = true; Chiaki.stopSession(false); } }
}
