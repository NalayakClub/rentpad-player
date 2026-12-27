import QtQuick
import org.streetpea.chiaking
import rentpad.player
import "."

// The first screen: your booking on the left, the play button on the right.
FocusScope {
    id: home
    readonly property bool signedIn: Chiaki.settings.psnRefreshToken !== "" && Chiaki.settings.psnAccountId !== ""
    // index is the place in the engine's own list, which connecting needs
    readonly property var everyPs5: Chiaki.hosts.map((h, i) => ({ index: i, name: h.name || h.address, ps5: h.ps5, near: h.discovered || h.manual, state: h.state || "", registered: h.registered, shown: h.display !== false })).filter((h) => h.shown)
    // PlayStation can keep listing a PS5 after its host removed the player, so an earlier host's stays out of the way,
    // and so does one the player hid. "Show" brings them all back.
    property bool showAll: false
    function earlier(h) {
        const whose = RentPad.playedPs5s[h.name];
        return whose !== undefined && !h.near && (!RentPad.hasBooking || (RentPad.host !== "" && whose !== RentPad.host));
    }
    readonly property var consoles: showAll ? everyPs5 : everyPs5.filter((h) => !earlier(h) && !RentPad.hiddenPs5s.includes(h.name))
    readonly property int away: everyPs5.length - consoles.length
    // Nothing booked, and only earlier hosts' PS5s on the account: there is nothing to look for yet
    readonly property bool idle: signedIn && !consoles.length && away > 0 && !RentPad.hasBooking
    property string picked: root.lastConsole
    readonly property var target: consoles.find((h) => h.name === picked) || (consoles.length === 1 ? consoles[0] : null)
    readonly property string phase: RentPad.phase
    readonly property string targetName: target ? target.name : ""
    // The booking on this PS5 is over. One in your own home isn't a booking, so it still plays
    readonly property bool usedUp: phase === "none" && target !== null && earlier(target)
    readonly property bool canPlay: signedIn && target !== null && !usedUp && (phase === "live" || phase === "none")
    // Play was already pressed on rentpad.in, so nobody has to press it twice
    // Never by itself on a PS5 that may be an earlier host's: then the player picks
    property bool chosenHere: false
    readonly property bool sure: chosenHere || (consoles.length === 1 && (targetName !== RentPad.bookedPs5 || RentPad.host === RentPad.bookedHost))
    readonly property bool starting: RentPad.startPending && canPlay && phase === "live" && sure
    onTargetNameChanged: if (starter.running) starter.restart()
    readonly property bool listing: !RentPad.hasBooking && RentPad.bookings.length > 0
    readonly property bool searching: signedIn && !consoles.length && !idle

    function hide(name) {
        showAll = false;
        RentPad.hidePs5(name);
    }

    function go() {
        if (!signedIn)
            root.showPSNTokenDialog("", false);
        else if (canPlay) {
            RentPad.startPending = false;
            root.playOn(target.name);
        }
    }

    // A moment to see which PS5 it is, or stop it. A PS5 in the same home may be the player's own,
    // so the host's gets longer to show up.
    Timer { id: starter; interval: home.target && home.target.near ? 8000 : 3000; running: home.starting && home.visible; onTriggered: home.go() }

    // A newly added PS5 can take a moment to show up on the account, also when another one is already there
    Timer { interval: home.searching ? 12000 : 30000; repeat: true; running: home.visible && (home.searching || (home.signedIn && RentPad.hasBooking)); onTriggered: Chiaki.refreshPsnToken() }

    Backdrop { anchors.fill: parent; energy: home.phase === "live" ? 0.55 : 0.1 }

    // Top bar
    Logo { x: 36; y: 26; size: 34 }
    Row {
        anchors { right: parent.right; rightMargin: 28; top: parent.top; topMargin: 24 }
        spacing: 6
        Btn { kind: "bare"; size: 15; text: "Controls"; onClicked: root.showControls() }
        Btn { kind: "bare"; size: 15; text: "Settings"; onClicked: root.showPlayerSettings() }
        Btn { kind: "bare"; size: 15; text: "My bookings"; onClicked: root.showBookings() }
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
                            text: home.phase === "live" ? "Your time is running" : home.phase === "before" ? "Coming up" : home.listing ? "Coming up" : RentPad.linked ? "Nothing booked" : "No booking open" }
                    }
                    Txt {
                        width: parent.width
                        heading: true
                        font.pixelSize: Math.min(92, Math.max(54, home.width * 0.066))
                        lineHeight: 0.88
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        // U+2060 keeps names like Spider-Man on one line
                        text: RentPad.hasBooking ? (RentPad.game || "Your session").replace(/-/g, "\u2060-\u2060") : home.listing ? "You’re booked" : "Ready when\nyou are"
                    }
                    Txt {
                        width: Math.min(parent.width, 480)
                        font.pixelSize: 19
                        color: Theme.muted
                        lineHeight: 1.2
                        text: RentPad.hasBooking ? (RentPad.host ? "On " + RentPad.host + "’s PS5" : "On your host’s PS5") + "  ·  " + RentPad.timeRange
                            : home.listing ? "It opens here by itself an hour before it starts."
                            : RentPad.linked ? "Book a PS5 on rentpad.in. Once it’s paid, it shows up here and starts on time."
                            : "Connect your RentPad account and your bookings show up here. Or press Play in your booking on rentpad.in."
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
                order: 1
                width: parent.width; height: coming.height
                visible: home.listing
                Column {
                    id: coming
                    width: Math.min(parent.width, 520)
                    spacing: 8
                    // Two when the PS5 picker needs the room
                    readonly property int most: home.signedIn && home.consoles.length > 1 ? 2 : 3
                    Repeater { model: RentPad.bookings.slice(0, coming.most); BookingRow { width: coming.width } }
                    Btn { visible: RentPad.bookings.length > coming.most; kind: "bare"; size: 15; text: "See all " + RentPad.bookings.length; onClicked: root.showBookings() }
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
                    Check {
                        visible: !RentPad.linked && (!RentPad.hasBooking || RentPad.linking)
                        ok: false
                        label: RentPad.linking ? "Say yes in your browser…" : "Connect RentPad"
                        action: RentPad.linking ? "Open it again" : "Connect"
                        onAct: RentPad.connectAccount()
                    }
                    Txt { width: Math.min(parent.width, 460); visible: text; font.pixelSize: 15; color: Theme.amber; text: RentPad.accountProblem }
                    Check { ok: home.signedIn; label: home.signedIn ? "Signed in to PlayStation" : "Sign in to PlayStation"; action: home.signedIn ? "" : "Sign in"; onAct: home.go() }
                    Check {
                        ok: home.consoles.length > 0
                        label: home.consoles.length > 1 ? home.consoles.length + " PS5s on your account" : home.consoles.length ? home.consoles[0].name + " found" : home.idle ? "The host’s PS5 shows up here once you’re booked" : home.signedIn ? "Looking for the host’s PS5…" : "Find the host’s PS5"
                        action: home.searching ? "Look again" : home.consoles.length === 1 ? "Not it? Hide" : ""
                        onAct: home.searching ? Chiaki.refreshPsnToken() : home.hide(home.consoles[0].name)
                    }
                    Btn {
                        visible: home.away > 0; kind: "bare"; size: 15
                        text: home.away > 1 ? home.away + " other PS5s hidden. Show" : "1 other PS5 hidden. Show"
                        onClicked: { RentPad.showHiddenPs5s(); home.showAll = true; }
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
                                onClicked: { home.picked = modelData.name; home.chosenHere = true; }
                            }
                        }
                        Btn { visible: home.target !== null; kind: "bare"; size: 15; text: "Hide " + home.targetName; onClicked: home.hide(home.targetName) }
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
            busy: home.starting
            progress: home.phase === "live" ? RentPad.progress : -1
            accent: home.phase === "live" && RentPad.secondsLeft <= 600 ? Theme.amber : Theme.pink
            label: !home.signedIn ? "Sign in to play" : home.phase === "before" ? (RentPad.secondsToStart > 3600 ? "Booked" : "Almost time") : home.starting ? "Starting…" : home.canPlay ? "Play" : home.usedUp ? "Session over" : home.idle ? (home.listing ? "Booked" : "Nothing booked") : home.consoles.length ? "Pick a PS5" : "Waiting for the PS5"
            note: !home.signedIn ? "With your PlayStation account, once" : home.phase === "before" ? (RentPad.startPending ? "Keep this open: it starts by itself on time" : "Play unlocks when your time starts") : home.starting ? "On " + home.target.name : home.canPlay ? home.target.name : home.usedUp || home.idle ? (RentPad.linked ? "Your next booking opens here by itself" : "Press Play on your next booking at rentpad.in") : home.consoles.length ? "Choose the host’s on the left" : "Ask your host if it’s on"
            onActivated: home.go()
        }
        Btn {
            anchors { horizontalCenter: portal.horizontalCenter; bottom: parent.bottom }
            visible: home.starting; kind: "bare"; size: 16; text: "Not now"
            onClicked: RentPad.startPending = false
        }
    }
}
