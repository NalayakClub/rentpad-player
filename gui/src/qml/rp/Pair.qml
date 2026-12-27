import QtQuick
import org.streetpea.chiaking
import rentpad.player
import "."

// A PS5 in the same home that PlayStation hasn't linked to this account. It can link this PC with a code.
// A host's PS5 never gets here: it is reached over the internet and pairs by itself.
Page {
    id: page
    property string host
    property bool ps5: true
    property bool busy: false
    property bool done: false
    property string problem
    readonly property string name: root.lastConsole || "This PS5"
    title: done ? "Linked" : "Link this PC to " + name
    intro: done ? "Starting your game…" : name + " is in the same home as this PC, but it isn’t linked to your PlayStation account yet."
    onBack: if (!busy && !done) { root.cancelAutoPlay(); root.showMainView(); }

    function link() {
        if (busy || done || !field.acceptableInput) return;
        problem = "";
        busy = true;
        const started = Chiaki.registerHost(host, Chiaki.settings.psnAccountId, field.text, "", false, ps5 ? 1000100 : 1000, (message, ok, finished) => {
            if (!finished) return;
            page.busy = false;
            if (ok) { page.done = true; carryOn.start(); }
            else page.wrong();
        });
        if (!started) { busy = false; wrong(); }
    }
    function wrong() {
        field.text = "";
        field.forceActiveFocus();
        problem = "That didn’t link. Get a new code on the PS5 and check that its user is the PlayStation account you signed in with here.";
    }
    // The engine saves the pairing right after it tells us
    Timer { id: carryOn; interval: 1600; onTriggered: root.continueAutoPlay() }
    // A user who was only just added can take a moment to show up. Then no code is needed
    Timer { interval: 10000; repeat: true; running: page.visible && !page.busy && !page.done; onTriggered: Chiaki.refreshPsnToken() }
    readonly property bool known: Chiaki.hosts.some((h) => (h.name || h.address) === root.lastConsole && h.duid && !h.registered)
    onKnownChanged: if (known && !busy && !done) root.playOn(root.lastConsole)

    Rectangle {
        width: parent.width; height: booked.height + 32; radius: 18
        visible: RentPad.hasBooking && !page.done
        color: "#33ffb648"; border.color: Theme.amber
        Txt { id: booked; x: 20; y: 16; width: parent.width - 40; font.pixelSize: 16
            text: "Is this " + (RentPad.host ? RentPad.host + "’s" : "your host’s") + " PS5? If not, go back: theirs shows up by itself once your user is on it." }
    }
    Column {
        width: parent.width
        spacing: 14
        visible: !page.done
        Txt { width: parent.width; font.pixelSize: 18; text: "1.  On the PS5, switch to the user with your PlayStation account. A guest won’t work." }
        Txt { width: parent.width; font.pixelSize: 18; text: "2.  Open Settings, System, Remote Play, Link Device. It shows an 8-digit code." }
        Txt { width: parent.width; font.pixelSize: 18; text: "3.  Type the code here." }
        Item {
            width: boxes.width; height: boxes.height
            Row {
                id: boxes
                spacing: 9
                opacity: page.busy ? 0.5 : 1
                Repeater {
                    model: 8
                    Rectangle {
                        required property int index
                        width: 56; height: 68; radius: 16
                        color: Theme.panelHigh
                        border.width: 2
                        border.color: field.activeFocus && field.text.length === index ? Theme.pink : Theme.line
                        Txt { anchors.centerIn: parent; heading: true; font.pixelSize: 36; text: field.text.charAt(parent.index) }
                    }
                }
            }
            TextInput {
                id: field
                width: 1; height: 1; opacity: 0
                focus: true
                enabled: !page.busy
                maximumLength: 8
                inputMethodHints: Qt.ImhDigitsOnly
                validator: RegularExpressionValidator { regularExpression: /[0-9]{8}/ }
                onAccepted: page.link()
                Accessible.name: "8-digit code from the PS5"
                Component.onCompleted: forceActiveFocus()
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: field.forceActiveFocus() }
        }
        Txt { width: parent.width; visible: text; color: Theme.amber; font.pixelSize: 16; text: page.problem; Accessible.role: Accessible.AlertMessage }
        Btn { kind: "solid"; text: page.busy ? "Linking…" : "Link and play"; enabled: field.acceptableInput && !page.busy; onClicked: page.link() }
    }
}
