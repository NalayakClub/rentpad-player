import QtQuick
import QtQuick.Window
import org.streetpea.chiaking
import rentpad.player

// Runs the whole app against the pretend engine and checks where each press leads.
Item {
    id: flow
    width: 1240; height: 780
    property var results: []
    property bool finished: false
    property int step: 0
    readonly property var app: loader.item
    Loader { id: loader; anchors.fill: parent; source: "qrc:/Main.qml" }

    function find(item, test) {
        if (!item) return null;
        if (test(item)) return item;
        for (const c of item.children) { const hit = find(c, test); if (hit) return hit; }
        return null;
    }
    function screen() {
        const stack = find(app, (i) => i.currentItem !== undefined && i.replaceEnter !== undefined);
        return stack && stack.currentItem ? String(stack.currentItem).split("_")[0].split("(")[0] : "none";
    }
    function page() { return find(app, (i) => i.currentItem !== undefined && i.replaceEnter !== undefined).currentItem; }
    function check(name, got, want) { results.push((got === want ? "PASS " : "FAIL ") + name + (got === want ? "" : ": got " + got + ", wanted " + want)); }
    function called(text) { return Chiaki.calls.filter((c) => c === text).length; }

    readonly property var ps5: ({ name: "PS5-Home", duid: "x", ps5: true, registered: false, display: true, discovered: false, manual: false })
    readonly property var session: ({ connected: true, muted: true, cantDisplay: false, measuredBitrate: 14, averagePacketLoss: 0, host: "x", framesLost: 0 })
    readonly property var steps: [
        () => { check("opens on the home screen", screen(), "Home");
                Chiaki.settings.psnRefreshToken = "x"; Chiaki.settings.psnAccountId = "x"; Chiaki.hosts = [ps5];
                Object.assign(RentPad, { hasBooking: true, game: "EA SPORTS FC 26", host: "Aarav", phase: "live", secondsLeft: 3000 });
                app.playOn("PS5-Home"); },
        () => { check("Play asks the engine to connect", called("connect 0 PS5-Home"), 1);
                Chiaki.registDialogRequested("h", true, "x"); },
        () => { check("a new PC is paired by itself", called("autoRegister"), 1);
                Chiaki.showPsnView(); },
        () => { check("pairing shows the connecting screen", screen(), "Connecting");
                Chiaki.connectState = 4; },
        () => { Chiaki.hosts = [Object.assign({}, ps5, { registered: true })]; Chiaki.connectState = 5; },
        () => {}, () => {}, () => {}, // the "Paired" message stays up for 1.6 s
        () => { check("after pairing the same press starts the game", called("connect 0 PS5-Home"), 2);
                Chiaki.showPsnView(); Chiaki.connectState = 6; },
        () => { Chiaki.session = session; },
        () => { check("the session opens the game screen", screen(), "Game");
                Chiaki.window.hasVideo = true; Chiaki.window.loadingTransitionComplete = true; },
        () => { Chiaki.window.keysRequested(); check("F2 shows the keys", page().keysShown + " " + Chiaki.window.grabs, "true 0");
                Chiaki.window.keysRequested(); check("and hides them", page().keysShown, false);
                Chiaki.session = Object.assign({}, session, { keySet: 1 }); check("driving keys show their badge", page().badgeShown, true);
                Chiaki.session = Object.assign({}, session, { keySet: 2 }); check("flying keys explain taking off", page().flyHelp + " " + page().hintShown, "true false");
                Chiaki.session = session; check("and stop when walking", page().flyHelp, false);
                Chiaki.session = Object.assign({}, session, { twoSticks: true }); check("both sticks show the dials", page().dialsShown, true);
                Chiaki.session = session;
                check("prompts are read while playing", RentPad.hints.active, true); },
        () => { check("keys go to the game, not the menus", Chiaki.window.grabs, 0);
                Chiaki.window.menuRequested(); },
        () => { check("the menu takes the keys", Chiaki.window.grabs, 1);
                check("and prompts aren't read behind it", RentPad.hints.active, false);
                page().openControls(); },
        () => { check("the menu opens the controls", page().controlsOpen + " " + page().menuOpen + " " + Chiaki.window.grabs, "true false 1");
                Chiaki.window.menuRequested(); },
        () => { check("closing them goes back to the game", page().controlsOpen + " " + Chiaki.window.grabs, "false 0");
                Chiaki.window.menuRequested(); Chiaki.window.menuRequested(); },
        () => { check("closing the menu gives them back", Chiaki.window.grabs, 0);
                RentPad.phase = "over"; RentPad.secondsLeft = 0; RentPad.timeUp(); },
        () => { check("time up stops the stream without sleep", called("stop false"), 1);
                check("time up shows the end screen", screen(), "Ended"); },
        () => { Object.assign(RentPad, { phase: "live", secondsLeft: 3600, bookingId: "next" }); RentPad.bookingChanged(); RentPad.linkReceived(); },
        () => { check("a new Play link leaves the end screen", screen(), "Home");
                app.showControls(); },
        () => { check("Controls opens", screen(), "Controls"); app.closeDialog(); app.showPlayerSettings(); },
        () => { check("Settings opens", screen(), "PlayerSettings"); app.showSettingsDialog(); },
        () => { check("Advanced opens", screen(), "SettingsDialog"); app.closeDialog(); app.closeDialog(); },
        () => { check("Back leads home", screen(), "Home"); app.showPSNTokenDialog("", true); },
        () => { check("Sign-in opens", screen(), "SignIn"); page().begin(); },
        () => { check("signing in uses our own window", page().stage + (RentPad.calls.indexOf("window https://example.test/login") >= 0), "windowtrue");
                RentPad.signInDismissed(); },
        () => { check("closing that window starts over", page().stage, "start"); page().begin(); RentPad.signInFailed(); },
        () => { check("no window: the browser way takes over", page().stage + page().byBrowser + called("openPsnLink"), "waitingtrue1");
                RentPad.signInAddressFound("https://example.test/redirect?code=1"); },
        () => { check("the address finishes signing in", page().stage + called("auth"), "finishing1"); app.showPcCheck(); },
        () => { check("PC check opens", screen(), "PcCheck"); },
        () => {},
        () => { check("it starts by itself", RentPad.calls.indexOf("check") >= 0, true); RentPad.check.due = true; page().leave(); },
        () => { check("skipping stops it and leads home", screen() + RentPad.check.running + RentPad.check.verdict, "Homefalseskipped"); finished = true; }
    ]
    Timer {
        interval: 450; repeat: true; running: !flow.finished
        onTriggered: {
            if (flow.step >= flow.steps.length) { flow.finished = true; return; }
            try { flow.steps[flow.step](); } catch (e) { flow.results.push("FAIL step " + flow.step + ": " + e); }
            flow.step++;
        }
    }
    function report() { return results.join("\n"); }
}
