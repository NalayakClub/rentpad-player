import QtQuick
import org.streetpea.chiaking
import rentpad.player
import "."

// PlayStation sign-in, on Sony's own page in a small window that closes itself when it's done.
// On a PC that can't show it, the normal browser does the same; the app then needs the address
// Sony ends on, which it picks up when the player copies it.
FocusScope {
    id: page
    property bool expired: false
    property string stage: "start"      // start, window, waiting, finishing, failed
    property bool byBrowser: false      // the backup way, with the address to copy
    property string problem

    function begin() {
        problem = "";
        if (!byBrowser && RentPad.openSignIn(Chiaki.psnLoginUrl()))
            stage = "window";
        else
            beginInBrowser();
    }
    function beginInBrowser() {
        RentPad.closeSignIn();
        problem = "";
        byBrowser = true;
        stage = "waiting";
        Chiaki.openPsnLink();
        RentPad.waitForSignIn();
    }
    function finish(address) {
        if (!Chiaki.checkPsnRedirectURL(address)) {
            problem = "That isn’t the right address. After signing in, copy the whole address from the top of the browser.";
            return;
        }
        RentPad.stopWaitingForSignIn();
        problem = "";
        stage = "finishing";
        Chiaki.initPsnAuth(address, function (msg, ok, done) {
            if (!done)
                return;
            if (ok) {
                Chiaki.settings.remotePlayAsk = false;
                root.showMainView();
            } else {
                page.stage = "failed";
                page.problem = page.byBrowser ? "PlayStation didn’t accept that sign-in. The address only works once and for a short time, so please sign in again."
                    : "PlayStation didn’t accept that sign-in. Please try once more.";
            }
        });
    }
    Component.onDestruction: { RentPad.stopWaitingForSignIn(); RentPad.closeSignIn(); }
    Keys.onEscapePressed: root.showMainView()

    Connections {
        target: RentPad
        function onSignInAddressFound(address) { page.finish(address); }
        function onSignInDismissed() { if (page.stage === "window") page.stage = "start"; }
        function onSignInFailed() { page.beginInBrowser(); }
    }

    Backdrop { anchors.fill: parent; energy: page.stage === "finishing" ? 1 : 0.3 }
    Btn { x: 28; y: 24; text: "‹  Back"; size: 15; onClicked: root.showMainView() }

    Row {
        anchors.centerIn: parent
        width: Math.min(parent.width - 100, 1040)
        spacing: 50

        Rise {
            width: parent.width * 0.46
            height: words.height
            anchors.verticalCenter: parent.verticalCenter
            Column {
                id: words
                width: parent.width
                spacing: 16
                Txt { width: parent.width; heading: true; font.pixelSize: 58; lineHeight: 0.92; text: page.expired ? "Sign in again" : "Sign in to PlayStation" }
                Txt { width: parent.width; font.pixelSize: 18; color: Theme.muted; lineHeight: 1.25
                    text: page.expired ? "PlayStation signed this PC out. Sign in once more to keep playing."
                        : "Use the same account the host added to their PS5. You sign in on Sony’s own page. RentPad doesn’t read or keep your password." }
                Txt { width: parent.width; font.pixelSize: 16; color: Theme.amber; visible: text; text: page.problem }
                Item { width: 1; height: 6 }
                Btn {
                    kind: "solid"; size: 20; focus: true
                    enabled: page.stage !== "finishing"
                    text: page.stage === "finishing" ? "Signing you in…" : page.stage === "waiting" ? "Open the page again" : page.stage === "window" ? "Start again" : page.byBrowser ? "Open Sony’s sign-in page" : "Sign in"
                    onClicked: page.begin()
                }
                Btn {
                    kind: "bare"; size: 15
                    visible: page.stage !== "finishing"
                    text: page.byBrowser ? "Sign in here in the app instead" : "Use my browser instead"
                    onClicked: {
                        if (!page.byBrowser) { page.beginInBrowser(); return; }
                        RentPad.stopWaitingForSignIn();
                        page.byBrowser = false;
                        page.begin();
                    }
                }
            }
        }

        Column {
            width: parent.width * 0.54 - 50
            anchors.verticalCenter: parent.verticalCenter
            spacing: 14
            Repeater {
                model: !page.byBrowser ? [
                    { t: "Sign in on Sony’s page", d: "It opens in a small window. The top of it shows Sony’s address." },
                    { t: "That’s it", d: "The window closes by itself and you’re ready to play." }
                ] : [
                    { t: "Sign in on Sony’s page", d: "It opens in your browser." },
                    { t: "Wait for the plain page", d: "It may be blank or just say “redirect”. That’s right, you’re done there." },
                    { t: "Copy its address", d: "Click the address bar, then press Ctrl + C. This window carries on by itself." }
                ]
                Rise {
                    id: step
                    required property var modelData
                    required property int index
                    order: index + 1
                    width: parent.width
                    height: card.height
                    readonly property bool now: page.stage === "waiting" ? index === 2 : page.stage === "finishing" ? false : index === 0
                    Rectangle {
                        id: card
                        width: parent.width
                        height: lines.height + 40
                        radius: 24
                        color: step.now ? "#e6211a3c" : "#9917122a"
                        border.width: step.now ? 2 : 1
                        border.color: step.now ? Theme.pink : Theme.line
                        Behavior on border.color { ColorAnimation { duration: Theme.medium } }
                        Rectangle {
                            id: number
                            x: 20; anchors.verticalCenter: parent.verticalCenter
                            width: 46; height: 46; radius: 15
                            color: page.stage === "finishing" ? Theme.green : step.now ? Theme.pink : Theme.panelHigh
                            Behavior on color { ColorAnimation { duration: Theme.medium } }
                            Txt { anchors.centerIn: parent; heading: true; font.pixelSize: 26; text: step.index + 1; color: step.now || page.stage === "finishing" ? "#1a0612" : Theme.muted }
                            SequentialAnimation on scale {
                                running: step.now && page.stage === "waiting" && Theme.motion
                                paused: running && Theme.resting
                                loops: Animation.Infinite
                                alwaysRunToEnd: true
                                NumberAnimation { to: 1.12; duration: 600; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine }
                            }
                        }
                        Column {
                            id: lines
                            anchors { left: number.right; leftMargin: 18; right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
                            spacing: 3
                            Txt { width: parent.width; font.pixelSize: 19; font.weight: Font.Bold; text: step.modelData.t }
                            Txt { width: parent.width; font.pixelSize: 15; color: Theme.muted; text: step.modelData.d }
                        }
                    }
                }
            }
            Btn {
                kind: "bare"; size: 15
                visible: page.stage === "waiting"
                text: "I copied it, but nothing happened"
                onClicked: page.finish(RentPad.clipboardText())
            }
        }
    }
}
