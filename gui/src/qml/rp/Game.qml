import QtQuick
import QtQuick.Window
import org.streetpea.chiaking
import rentpad.player
import "."

// Everything drawn over the game: the loading screen, the clock, the menu and messages.
// Nothing here animates while the game is on screen, so it never costs you frames.
FocusScope {
    id: game
    property bool loading: true
    property string problem
    property string problemText
    property bool menuOpen: false
    property bool leaving: false
    property bool controlsOpen: false
    property bool askPin: false
    property bool keysOpen: false
    readonly property bool keysShown: playing && keysOpen && !takesInput
    readonly property int keySet: Chiaki.session && Chiaki.session.keySet ? Chiaki.session.keySet : 0
    readonly property bool dialsShown: playing && !takesInput && Chiaki.session !== null && Chiaki.session.twoSticks === true
    // Stays up the whole time: with these keys on, W no longer walks
    readonly property bool badgeShown: playing && !takesInput && keySet > 0 && !keysOpen
    function keyFor(action) { const k = RentPad.keys.find((e) => e.set === keySet && e.action === action); return k && k.inputs.length ? k.inputs[0] : "–"; }
    // Your keys over the game's own button symbols
    readonly property bool promptsOn: playing && !takesInput && RentPad.hints.wanted && !Chiaki.controllers.length && Chiaki.settings.keyboardEnabled
    Binding { target: RentPad.hints; property: "active"; value: game.promptsOn }
    // How to take off, for a while after the flying keys come on
    readonly property bool flyHelp: playing && !takesInput && keySet === 2 && !dialsShown && !keysOpen && flyTimer.running
    // Got into something that isn't a car. Stops asking once you know.
    property int flyAsks: 3
    readonly property bool askFly: playing && !takesInput && keySet === 0 && !dialsShown && !keysOpen && askTimer.running
    onFlyHelpChanged: Chiaki.window.requestOverlayUpdate()
    onAskFlyChanged: Chiaki.window.requestOverlayUpdate()
    Timer { id: flyTimer; interval: 20000 }
    Timer { id: askTimer; interval: 7000 }
    property string speedName
    property double speed: 1
    readonly property bool speedShown: playing && !takesInput && speedTimer.running
    property int warned: 0
    // With the OpenGL fallback the video can't be drawn under a menu, so it gets its own window
    readonly property bool ownWindow: Chiaki.window.runtimeRendererBackend === 1
    readonly property bool blocked: Chiaki.session ? Chiaki.session.cantDisplay && Chiaki.window.hasVideo : false
    readonly property bool playing: !loading && !problem
    readonly property bool takesInput: menuOpen || controlsOpen || askPin || blocked || problem !== ""
    readonly property bool lastMinute: RentPad.phase === "live" && RentPad.secondsLeft <= 60
    readonly property bool clockShown: playing && RentPad.hasBooking && !menuOpen && !controlsOpen && (intro.running || warnTimer.running || lastMinute)
    readonly property bool hintShown: playing && !menuOpen && !controlsOpen && !blocked && !keysOpen && !flyHelp && !askFly && !Chiaki.window.mouseCaptured && Chiaki.settings.keyboardEnabled && hint.running

    onTakesInputChanged: {
        if (takesInput)
            Chiaki.window.grabInput();
        else
            Chiaki.window.releaseInput();
        Chiaki.window.setOverlayInteractionActive(takesInput);
        Chiaki.window.requestOverlayUpdate();
    }
    onPlayingChanged: if (playing) { intro.restart(); hint.restart(); RentPad.playingOn(root.lastConsole); }
    onClockShownChanged: Chiaki.window.requestOverlayUpdate()
    onHintShownChanged: Chiaki.window.requestOverlayUpdate()
    onKeysShownChanged: Chiaki.window.requestOverlayUpdate()
    onKeySetChanged: {
        askTimer.stop();
        if (keySet === 2) { flyAsks = 0; flyTimer.restart(); } else flyTimer.stop();
        Chiaki.window.requestOverlayUpdate();
    }
    onDialsShownChanged: Chiaki.window.requestOverlayUpdate()
    onBadgeShownChanged: Chiaki.window.requestOverlayUpdate()
    onSpeedShownChanged: Chiaki.window.requestOverlayUpdate()

    function refreshLoading() { loading = !(Chiaki.window.loadingTransitionComplete || (Chiaki.settings.audioVideoDisabled & 0x02)); }
    function openMenu(confirmLeave) {
        if (askPin || problem || blocked)
            return;
        leaving = confirmLeave;
        RentPad.refreshKeys();
        menuOpen = true;
    }
    function closeMenu() { menuOpen = false; leaving = false; }
    function openControls() { controlsOpen = true; closeMenu(); }
    function closeControls() { controlsOpen = false; hint.restart(); }
    function start() {
        Chiaki.window.keepVideo = true;
        problem = "";
        refreshLoading();
    }
    Component.onCompleted: start()
    Component.onDestruction: {
        RentPad.hints.active = false;
        Chiaki.window.keepVideo = false;
        Chiaki.window.setStatsOverlayActive(false);
        if (takesInput) {
            Chiaki.window.releaseInput();
            Chiaki.window.setOverlayInteractionActive(false);
        }
    }

    readonly property bool statsShown: Chiaki.settings.showStreamStats && playing && !menuOpen
    onStatsShownChanged: Chiaki.window.setStatsOverlayActive(statsShown)

    Timer { id: intro; interval: 7000 }
    Timer { id: hint; interval: 9000 }
    Timer { id: warnTimer; interval: 9000 }
    Timer { id: speedTimer; interval: 2000 }

    Connections {
        target: Chiaki
        function onSessionChanged() {
            if (Chiaki.session)
                game.start();
            else if (!game.problem)
                root.showMainView();
        }
        function onSessionError(title, text) {
            game.closeMenu();
            game.controlsOpen = false;
            game.askPin = false;
            game.problem = title;
            game.problemText = text;
        }
        function onSessionPinDialogRequested() { game.closeMenu(); game.controlsOpen = false; game.askPin = true; }
        // Closing the window while playing asks first
        function onSessionStopDialogRequested() { game.controlsOpen = false; game.openMenu(true); }
    }
    Connections {
        target: Chiaki.window
        function onLoadingTransitionCompleteChanged() {
            if (Chiaki.window.loadingTransitionComplete) {
                game.loading = false;
                Chiaki.window.noteLoadingTransitionComplete();
                Chiaki.window.requestOverlayUpdate();
            } else if (Chiaki.session) {
                game.refreshLoading();
            }
        }
        function onMenuRequested() { game.controlsOpen ? game.closeControls() : game.menuOpen ? game.closeMenu() : game.openMenu(false); }
        function onKeysRequested() { if (game.playing && !game.takesInput) game.keysOpen = !game.keysOpen; }
        function onMouseCapturedChanged() { if (!Chiaki.window.mouseCaptured) hint.restart(); }
    }
    Connections {
        target: Chiaki.session
        ignoreUnknownSignals: true
        function onConnectedChanged() { if (Chiaki.settings.audioVideoDisabled & 0x02) game.loading = false; }
        function onMouseSpeedChanged(aiming, speed) { game.speedName = aiming ? "Aim speed" : "Look speed"; game.speed = speed; speedTimer.restart(); Chiaki.window.requestOverlayUpdate(); }
        function onMaybeFlying() { if (game.playing && game.flyAsks > 0) { game.flyAsks--; askTimer.restart(); } }
        function onSticksChanged() { if (game.dialsShown) Chiaki.window.requestOverlayUpdate(); }
    }
    Connections {
        target: RentPad.hints
        function onPromptsChanged() { Chiaki.window.requestOverlayUpdate(); }
    }
    Connections {
        target: RentPad
        function onMinutesLeft(minutes) { game.warned = minutes; warnTimer.restart(); }
        // The next hour was opened from rentpad.in without stopping
        function onBookingChanged() { if (game.playing) { RentPad.playingOn(root.lastConsole); intro.restart(); } }
        function onTick() { if (game.clockShown) Chiaki.window.requestOverlayUpdate(); }
    }

    // ---- Loading and problems ----
    Item {
        id: cover
        anchors.fill: parent
        opacity: game.loading || game.problem ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 450 } }

        Backdrop { anchors.fill: parent; energy: game.problem ? 0 : 1; running: Theme.motion && cover.visible }
        Logo { x: 36; y: 26; size: 34 }
        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width - 120, 980)
            spacing: 24
            Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; heading: true; font.pixelSize: 58; text: game.problem ? "The game stopped" : RentPad.game ? "Opening " + RentPad.game : "Opening your game" }
            Txt { width: Math.min(parent.width, 640); anchors.horizontalCenter: parent.horizontalCenter; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 18; lineHeight: 1.2; color: Theme.muted; visible: text
                text: game.problem ? (game.problemText || game.problem) : "" }
            Item { width: 1; height: 8 }
            SignalLine { width: parent.width; reach: game.problem ? 0.6 : 1; broken: game.problem !== ""; done: !game.problem; animate: Theme.motion && cover.visible; rightName: RentPad.host ? RentPad.host + "’s PS5" : root.lastConsole || "The PS5" }
            KeyStrip { anchors.horizontalCenter: parent.horizontalCenter; visible: !game.problem }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12
                visible: game.problem !== ""
                Btn { id: again; kind: "solid"; size: 18; text: "Connect again"; focus: true; onClicked: root.playOn(root.lastConsole) }
                Btn { size: 18; text: "Back"; onClicked: root.showMainView() }
            }
        }
    }

    // ---- Your keys on the game's buttons ----
    PromptKeys { anchors.fill: parent; visible: game.promptsOn && !game.ownWindow; keySet: game.dialsShown ? 0 : game.keySet }

    // ---- Clock and hint over the game ----
    component Pill: Rectangle {
        default property alias content: inner.data
        width: inner.childrenRect.width + 40
        height: 50
        radius: 25
        color: "#d90f0b1c"
        border.color: "#552e2650"
        Item { id: inner; x: 20; height: parent.height }
    }
    component ClockPill: Pill {
        border.width: game.lastMinute || warnTimer.running ? 2 : 1
        border.color: game.lastMinute ? Theme.pink : warnTimer.running ? Theme.amber : "#552e2650"
        Row {
            height: parent.height
            spacing: 12
            Mark { width: 18; height: 18; tint: game.lastMinute ? Theme.pink : warnTimer.running ? Theme.amber : Theme.pink; anchors.verticalCenter: parent.verticalCenter }
            Txt { anchors.verticalCenter: parent.verticalCenter; heading: true; font.pixelSize: 28; font.features: ({ "tnum": 1 }); wrapMode: Text.NoWrap; text: Theme.clock(RentPad.secondsLeft) }
            Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 15; color: Theme.muted; wrapMode: Text.NoWrap
                text: game.lastMinute ? "Save your game now" : warnTimer.running ? (game.warned === 1 ? "1 minute left" : game.warned + " minutes left. Find a place to save.") : "left" }
        }
    }
    component HintPill: Pill {
        Row {
            height: parent.height
            spacing: 10
            Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 16; wrapMode: Text.NoWrap; visible: RentPad.mouseLook; text: "Click to look with the mouse" }
            KeyCap { anchors.verticalCenter: parent.verticalCenter; text: "F8" }
            Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 16; color: Theme.muted; wrapMode: Text.NoWrap; text: RentPad.mouseLook ? "gives the pointer back" : "looks with the mouse" }
            KeyCap { anchors.verticalCenter: parent.verticalCenter; text: "F2" }
            Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 16; color: Theme.muted; wrapMode: Text.NoWrap; text: "shows the keys" }
            KeyCap { anchors.verticalCenter: parent.verticalCenter; text: "F1" }
            Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 16; color: Theme.muted; wrapMode: Text.NoWrap; text: "menu" }
        }
    }
    component SpeedPill: Pill {
        Row {
            height: parent.height
            spacing: 12
            Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 16; font.weight: Font.DemiBold; wrapMode: Text.NoWrap; text: game.speedName }
            Txt { anchors.verticalCenter: parent.verticalCenter; heading: true; font.pixelSize: 26; color: Theme.pink; wrapMode: Text.NoWrap; text: game.speed.toFixed(2) }
            KeyCap { anchors.verticalCenter: parent.verticalCenter; text: "F9" }
            Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 16; color: Theme.muted; wrapMode: Text.NoWrap; text: "slower" }
            KeyCap { anchors.verticalCenter: parent.verticalCenter; text: "F10" }
            Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 16; color: Theme.muted; wrapMode: Text.NoWrap; text: "faster" }
        }
    }
    SpeedPill { visible: game.speedShown && !game.ownWindow; anchors { top: parent.top; topMargin: 84; horizontalCenter: parent.horizontalCenter } }
    ClockPill { visible: game.clockShown && !game.ownWindow; anchors { top: parent.top; topMargin: 22; horizontalCenter: parent.horizontalCenter } }
    HintPill { visible: game.hintShown && !game.ownWindow; anchors { bottom: parent.bottom; bottomMargin: 34; horizontalCenter: parent.horizontalCenter } }

    component Badge: Pill {
        height: 44
        radius: 22
        Row {
            height: parent.height
            spacing: 10
            Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 15; font.weight: Font.DemiBold; wrapMode: Text.NoWrap; text: game.keySet === 2 ? "Flying keys" : "Driving keys" }
            KeyCap { anchors.verticalCenter: parent.verticalCenter; text: game.keyFor(game.keySet === 2 ? "flying_keys" : "driving_keys") }
            Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 15; color: Theme.muted; wrapMode: Text.NoWrap; text: "to walk" }
        }
    }
    component Say: Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 16; wrapMode: Text.NoWrap }
    component FlyPill: Pill {
        readonly property bool byMouse: RentPad.flyWithMouse && Chiaki.window.mouseCaptured
        Row {
            height: parent.height
            spacing: 10
            Say { text: "Hold" }
            KeyCap { anchors.verticalCenter: parent.verticalCenter; text: game.keyFor("r2") }
            Say { text: "for speed, then hold" }
            KeyCap { anchors.verticalCenter: parent.verticalCenter; text: game.keyFor("ls_down") }
            Say { text: byMouse ? "or pull the mouse back to climb" : "to climb" }
            KeyCap { anchors.verticalCenter: parent.verticalCenter; text: game.keyFor("square") }
            KeyCap { anchors.verticalCenter: parent.verticalCenter; text: game.keyFor("circle") }
            Say { color: Theme.muted; text: "turn" }
            KeyCap { anchors.verticalCenter: parent.verticalCenter; text: game.keyFor("l3") }
            Say { color: Theme.muted; text: "wheels" }
            KeyCap { anchors.verticalCenter: parent.verticalCenter; text: game.keyFor("triangle") }
            Say { color: Theme.muted; text: "get out" }
        }
    }
    component AskFlyPill: Pill {
        Row {
            height: parent.height
            spacing: 10
            Say { text: "In a plane or helicopter? Press" }
            KeyCap { anchors.verticalCenter: parent.verticalCenter; text: game.keyFor("flying_keys") }
            Say { text: "to fly" }
        }
    }
    FlyPill { visible: game.flyHelp && !game.ownWindow; anchors { bottom: parent.bottom; bottomMargin: 34; horizontalCenter: parent.horizontalCenter } }
    AskFlyPill { visible: game.askFly && !game.ownWindow; anchors { bottom: parent.bottom; bottomMargin: 34; horizontalCenter: parent.horizontalCenter } }
    // Top right: games put their own button prompts at the bottom
    Badge { visible: game.badgeShown && !game.ownWindow; anchors { right: parent.right; top: parent.top; margins: 22 } }
    StickDials { visible: game.dialsShown && !game.ownWindow; anchors { bottom: parent.bottom; bottomMargin: 30; horizontalCenter: parent.horizontalCenter } }
    Loader {
        active: game.keysShown && !game.ownWindow
        anchors { left: parent.left; leftMargin: 20; verticalCenter: parent.verticalCenter }
        scale: item ? Math.min(1, (game.height - 40) / item.height) : 1
        transformOrigin: Item.Left
        sourceComponent: KeysCard { keySet: game.dialsShown ? 0 : game.keySet }
    }

    // ---- Things the PS5 won't show ----
    Item {
        anchors.fill: parent
        visible: game.blocked
        Rectangle { anchors.fill: parent; color: "#cc0a0812" }
        Column {
            anchors.centerIn: parent
            width: 620
            spacing: 18
            Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; heading: true; font.pixelSize: 44; text: "The PS5 won’t stream this screen" }
            Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 18; color: Theme.muted; text: "Some videos and apps are blocked by the PS5 itself. Go back to its home screen to keep playing." }
            Btn { anchors.horizontalCenter: parent.horizontalCenter; kind: "solid"; size: 18; focus: game.blocked; text: "PS5 home screen"; onClicked: Chiaki.sessionGoHome() }
        }
    }

    // ---- Menu ----
    Item {
        anchors.fill: parent
        visible: slide.x > -slide.width && !game.ownWindow
        enabled: game.menuOpen
        Rectangle { anchors.fill: parent; color: "#0a0812"; opacity: 0.55 * (1 + slide.x / slide.width) }
        MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: game.closeMenu() }
        GameMenu {
            id: slide
            height: parent.height
            width: Math.min(460, parent.width)
            x: game.menuOpen ? 0 : -width
            leaving: game.leaving
            active: game.menuOpen && !game.ownWindow
            Behavior on x { NumberAnimation { duration: Theme.medium; easing.type: Easing.OutCubic } }
            onClosed: game.closeMenu()
            onLeaveChosen: { game.closeMenu(); Chiaki.stopSession(false); }
            onControlsChosen: game.openControls()
        }
    }
    Component { id: controlsPage; Controls { inGame: true; focus: true; onFinished: game.closeControls() } }
    Loader { anchors.fill: parent; focus: active; active: game.controlsOpen && !game.ownWindow; sourceComponent: controlsPage; onLoaded: item.forceActiveFocus() }
    PinCard {
        id: pin
        anchors.fill: parent
        visible: game.askPin && !game.ownWindow
        onEntered: (code) => { game.askPin = false; Chiaki.enterPin(code); }
        onCancelled: { game.askPin = false; Chiaki.stopSession(false); }
    }

    // ---- The same pieces in windows of their own, for the OpenGL fallback ----
    readonly property point corner: { game.width; game.height; Chiaki.window.x; Chiaki.window.y; return game.mapToGlobal(0, 0); }
    component Floating: Window {
        transientParent: Chiaki.window
        flags: Qt.Tool | Qt.FramelessWindowHint
        color: "transparent"
        onVisibleChanged: if (visible && !(flags & Qt.WindowTransparentForInput)) requestActivate()
    }
    Floating {
        visible: game.ownWindow && game.menuOpen
        x: game.corner.x; y: game.corner.y
        width: 460; height: game.height
        GameMenu { anchors.fill: parent; leaving: game.leaving; active: game.ownWindow && game.menuOpen; focus: true; onClosed: game.closeMenu(); onLeaveChosen: { game.closeMenu(); Chiaki.stopSession(false); } onControlsChosen: game.openControls() }
    }
    Floating {
        visible: game.ownWindow && game.controlsOpen
        x: game.corner.x; y: game.corner.y
        width: game.width; height: game.height
        Loader { anchors.fill: parent; focus: true; active: parent.visible; sourceComponent: controlsPage; onLoaded: item.forceActiveFocus() }
    }
    Floating {
        visible: game.ownWindow && game.askPin
        x: game.corner.x; y: game.corner.y
        width: game.width; height: game.height
        PinCard { anchors.fill: parent; focus: true; visible: parent.visible; onEntered: (code) => { game.askPin = false; Chiaki.enterPin(code); } onCancelled: { game.askPin = false; Chiaki.stopSession(false); } }
    }
    component Glass: Floating { flags: Qt.ToolTip | Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus }
    Glass {
        visible: game.ownWindow && game.promptsOn && RentPad.hints.prompts.length > 0
        x: game.corner.x; y: game.corner.y
        width: game.width; height: game.height
        PromptKeys { anchors.fill: parent; keySet: game.dialsShown ? 0 : game.keySet }
    }
    Glass {
        visible: game.ownWindow && game.speedShown
        width: ownSpeed.width; height: ownSpeed.height
        x: game.corner.x + (game.width - width) / 2; y: game.corner.y + 84
        SpeedPill { id: ownSpeed }
    }
    Glass {
        visible: game.ownWindow && game.badgeShown
        width: ownBadge.width; height: ownBadge.height
        x: game.corner.x + game.width - width - 22; y: game.corner.y + 22
        Badge { id: ownBadge }
    }
    Glass {
        visible: game.ownWindow && game.flyHelp
        width: ownFly.width; height: ownFly.height
        x: game.corner.x + (game.width - width) / 2; y: game.corner.y + game.height - height - 34
        FlyPill { id: ownFly }
    }
    Glass {
        visible: game.ownWindow && game.askFly
        width: ownAsk.width; height: ownAsk.height
        x: game.corner.x + (game.width - width) / 2; y: game.corner.y + game.height - height - 34
        AskFlyPill { id: ownAsk }
    }
    Glass {
        visible: game.ownWindow && game.dialsShown
        width: ownDials.width; height: ownDials.height
        x: game.corner.x + (game.width - width) / 2; y: game.corner.y + game.height - height - 30
        StickDials { id: ownDials }
    }
    Glass {
        visible: game.ownWindow && game.keysShown
        width: ownKeys.width * ownKeys.scale; height: ownKeys.height * ownKeys.scale
        x: game.corner.x + 20; y: game.corner.y + (game.height - height) / 2
        KeysCard { id: ownKeys; keySet: game.dialsShown ? 0 : game.keySet; scale: Math.min(1, (game.height - 40) / height); transformOrigin: Item.TopLeft }
    }
    Floating {
        flags: Qt.ToolTip | Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
        visible: game.ownWindow && (game.clockShown || game.hintShown)
        x: game.corner.x + (game.width - width) / 2; y: game.corner.y + 20
        width: 760; height: 116
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10
            ClockPill { visible: game.clockShown; anchors.horizontalCenter: parent.horizontalCenter }
            HintPill { visible: game.hintShown; anchors.horizontalCenter: parent.horizontalCenter }
        }
    }
}
