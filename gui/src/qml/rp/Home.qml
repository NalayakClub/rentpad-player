import QtQuick
import org.streetpea.chiaking
import rentpad.player
import "."

// The first screen: your booking on the left, the play button on the right.
FocusScope {
    id: home
    readonly property bool signedIn: Chiaki.settings.psnRefreshToken !== "" && Chiaki.settings.psnAccountId !== ""
    // index is the place in the engine's own list, which connecting needs
    readonly property var consoles: Chiaki.hosts.map((h, i) => ({ index: i, name: h.name || h.address, ps5: h.ps5, near: h.discovered || h.manual, state: h.state || "", registered: h.registered, shown: h.display !== false })).filter((h) => h.shown)
    property string picked: root.lastConsole
    readonly property var target: consoles.find((h) => h.name === picked) || (consoles.length === 1 ? consoles[0] : null)
    readonly property string phase: RentPad.phase
    readonly property bool canPlay: signedIn && target !== null && (phase === "live" || phase === "none")
    readonly property bool searching: signedIn && !consoles.length

    function go() {
        if (!signedIn)
            root.showPSNTokenDialog("", false);
        else if (canPlay)
            root.playOn(target.name);
    }

    // A newly added PS5 can take a moment to show up on the account
    Timer { interval: 12000; repeat: true; running: home.searching && home.visible; onTriggered: Chiaki.refreshPsnToken() }

    Backdrop { anchors.fill: parent; energy: home.phase === "live" ? 0.55 : 0.1 }

    // Top bar
    Logo { x: 36; y: 26; size: 34 }
    Row {
        anchors { right: parent.right; rightMargin: 28; top: parent.top; topMargin: 24 }
        spacing: 6
        Btn { kind: "bare"; size: 15; text: "Controls"; onClicked: root.showControls() }
        Btn { kind: "bare"; size: 15; text: "Settings"; onClicked: root.showPlayerSettings() }
        Btn { kind: "bare"; size: 15; text: "My bookings"; onClicked: RentPad.openSite("/bookings") }
    }

    Item {
        anchors { fill: parent; topMargin: 90; bottomMargin: 30; leftMargin: Math.max(36, parent.width * 0.07); rightMargin: Math.max(20, parent.width * 0.05) }

        Column {
            id: left
            width: parent.width * 0.5
            anchors.verticalCenter: parent.verticalCenter
            spacing: 18

            Rise {
                width: parent.width; height: title.height
                Column {
                    id: title
                    width: parent.width
                    spacing: 10
                    Row {
                        spacing: 10
                        Rectangle {
                            width: 10; height: 10; radius: 5
                            anchors.verticalCenter: parent.verticalCenter
                            color: home.phase === "live" ? Theme.green : home.phase === "before" ? Theme.amber : Theme.faint
                            SequentialAnimation on opacity {
                                running: home.phase === "live" && Theme.motion
                                paused: running && Theme.resting
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.25; duration: 800 }
                                NumberAnimation { to: 1; duration: 800 }
                            }
                        }
                        Txt { font.pixelSize: 16; font.weight: Font.DemiBold; color: Theme.muted; wrapMode: Text.NoWrap
                            text: home.phase === "live" ? "Your time is running" : home.phase === "before" ? "Coming up" : "No booking open" }
                    }
                    Txt {
                        width: parent.width
                        heading: true
                        font.pixelSize: Math.min(92, Math.max(54, home.width * 0.066))
                        lineHeight: 0.88
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        // U+2060 keeps names like Spider-Man on one line
                        text: RentPad.hasBooking ? (RentPad.game || "Your session").replace(/-/g, "\u2060-\u2060") : "Ready when\nyou are"
                    }
                    Txt {
                        width: Math.min(parent.width, 480)
                        font.pixelSize: 19
                        color: Theme.muted
                        lineHeight: 1.2
                        text: RentPad.hasBooking ? (RentPad.host ? "On " + RentPad.host + "’s PS5" : "On your host’s PS5") + "  ·  " + RentPad.timeRange
                            : "Open your booking on rentpad.in and press Play. It opens right here, with your game and your time."
                    }
                }
            }

            Rise {
                order: 1
                width: parent.width; height: clock.height
                visible: RentPad.hasBooking
                Column {
                    id: clock
                    spacing: 0
                    Txt { font.pixelSize: 15; color: Theme.muted; text: home.phase === "before" ? "Starts in" : "Time left" }
                    Txt {
                        heading: true
                        font.pixelSize: 64
                        font.features: ({ "tnum": 1 })
                        wrapMode: Text.NoWrap
                        color: home.phase === "live" && RentPad.secondsLeft <= 600 ? Theme.amber : Theme.ink
                        text: home.phase === "before" && RentPad.secondsToStart >= 86400 ? Theme.spoken(RentPad.secondsToStart) : Theme.clock(home.phase === "before" ? RentPad.secondsToStart : RentPad.secondsLeft)
                    }
                }
            }

            Rise {
                order: 2
                width: parent.width; height: ready.height
                Column {
                    id: ready
                    width: parent.width
                    spacing: 10
                    component Check: Row {
                        id: check
                        property bool ok
                        property string label
                        property string action
                        signal act()
                        spacing: 12
                        Rectangle {
                            width: 26; height: 26; radius: 9
                            anchors.verticalCenter: parent.verticalCenter
                            color: check.ok ? Theme.green : "transparent"
                            border.width: 2
                            border.color: check.ok ? Theme.green : Theme.faint
                            Behavior on color { ColorAnimation { duration: Theme.medium } }
                            Tick { anchors.centerIn: parent; visible: check.ok }
                        }
                        Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 17; wrapMode: Text.NoWrap; color: check.ok ? Theme.ink : Theme.muted; text: check.label }
                        Btn { anchors.verticalCenter: parent.verticalCenter; visible: check.action; kind: "bare"; size: 15; text: check.action; onClicked: check.act() }
                    }
                    Check { ok: home.signedIn; label: home.signedIn ? "Signed in to PlayStation" : "Sign in to PlayStation"; action: home.signedIn ? "" : "Sign in"; onAct: home.go() }
                    Check {
                        ok: home.consoles.length > 0
                        label: home.consoles.length > 1 ? home.consoles.length + " PS5s on your account" : home.consoles.length ? home.consoles[0].name + " found" : home.signedIn ? "Looking for the host’s PS5…" : "Find the host’s PS5"
                        action: home.searching ? "Look again" : ""
                        onAct: Chiaki.refreshPsnToken()
                    }
                    Check {
                        // This app is for keyboard and mouse: a DualSense belongs in Sony's own app.
                        readonly property bool sonyPad: Array.from(Chiaki.controllers).some((c) => c.playStation)
                        ok: !sonyPad && Chiaki.settings.keyboardEnabled
                        label: sonyPad ? "Have a DualSense? Use Sony’s PS Remote Play" : "Keyboard and mouse ready"
                        action: sonyPad ? "Get it" : "See the keys"
                        onAct: sonyPad ? Qt.openUrlExternally("https://www.playstation.com/remote-play/") : root.showControls()
                    }
                    Check {
                        readonly property string verdict: RentPad.check.verdict
                        ok: verdict === "good" || verdict === "warn"
                        label: verdict === "good" ? "This PC is ready" : verdict === "warn" ? "This PC can play" : verdict === "bad" ? "This PC needs a fix" : "Check that this PC can play"
                        action: verdict === "good" ? "" : verdict === "warn" ? "See the tip" : verdict === "bad" ? "See what" : "Check now"
                        onAct: root.showPcCheck()
                    }
                    Txt {
                        width: Math.min(parent.width, 460); visible: home.searching; font.pixelSize: 15; color: Theme.faint
                        text: "It shows up once your account is a user on the host’s PS5 (a guest doesn’t count) and Remote Play is on there."
                    }
                }
            }

            Rise {
                order: 3
                width: parent.width; height: chooser.height
                visible: home.signedIn && home.consoles.length > 1
                Column {
                    id: chooser
                    width: parent.width
                    spacing: 8
                    Txt { font.pixelSize: 15; color: Theme.muted; text: "Which one is the host’s?" }
                    Flow {
                        width: parent.width
                        spacing: 8
                        Repeater {
                            model: home.consoles
                            Btn {
                                required property var modelData
                                readonly property bool chosen: home.target !== null && home.target.name === modelData.name
                                size: 15
                                kind: chosen ? "solid" : "soft"
                                text: modelData.name
                                onClicked: home.picked = modelData.name
                            }
                        }
                    }
                }
            }
        }

        Portal {
            id: portal
            readonly property real side: Math.min(parent.height * 0.72, parent.width * 0.44, 470)
            width: side; height: side
            anchors { right: parent.right; rightMargin: parent.width * 0.02; verticalCenter: parent.verticalCenter; verticalCenterOffset: -34 }
            focus: true
            ready: !home.signedIn || home.canPlay
            progress: home.phase === "live" ? RentPad.progress : -1
            accent: home.phase === "live" && RentPad.secondsLeft <= 600 ? Theme.amber : Theme.pink
            label: !home.signedIn ? "Sign in to play" : home.phase === "before" ? "Almost time" : home.canPlay ? "Play" : home.consoles.length ? "Pick a PS5" : "Waiting for the PS5"
            note: !home.signedIn ? "It takes about a minute, once" : home.phase === "before" ? "Play unlocks when your time starts" : home.canPlay ? home.target.name : home.consoles.length ? "Choose the host’s on the left" : "Ask your host if it’s on"
            onActivated: home.go()
        }
    }
}
