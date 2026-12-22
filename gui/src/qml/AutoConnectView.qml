import QtQuick

import org.streetpea.chiaking
import rentpad.player
import "rp" as RP

// Shown while a PS5 on the same network is being woken up.
FocusScope {
    id: view
    property bool allowClose: false
    property string problem
    property bool leaving: false

    function cancel() {
        if (!allowClose || leaving)
            return;
        leaving = true;
        Chiaki.stopAutoConnect();
        root.showMainView();
    }

    Keys.onEscapePressed: cancel()
    Shortcut { sequence: "Ctrl+Q"; onActivated: view.cancel() }
    Timer { interval: 1500; running: true; onTriggered: view.allowClose = true }

    Connections {
        target: Chiaki
        function onWakeupStartFailed() { view.problem = "The PS5 didn’t wake up"; }
    }

    RP.Backdrop { anchors.fill: parent; energy: view.problem ? 0 : 1 }
    RP.Logo { x: 36; y: 26; size: 34 }

    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - 120, 980)
        spacing: 26
        RP.Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; heading: true; font.pixelSize: 56; text: view.problem || "Waking the PS5…" }
        RP.Txt {
            width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 18; color: RP.Theme.muted
            text: view.problem ? "Check that it’s in rest mode and connected to the internet, then try again." : "This can take up to half a minute."
        }
        Item { width: 1; height: 14 }
        RP.SignalLine {
            width: parent.width
            reach: view.problem ? 0.4 : 0.6
            broken: view.problem !== ""
            rightName: RentPad.host ? RentPad.host + "’s PS5" : root.lastConsole || "The PS5"
        }
        RP.Btn {
            anchors.horizontalCenter: parent.horizontalCenter
            kind: view.problem ? "solid" : "bare"; size: 17; focus: true
            text: view.problem ? "Back" : "Cancel"
            opacity: view.allowClose ? 1 : 0
            enabled: view.allowClose
            onClicked: view.cancel()
        }
    }
}
