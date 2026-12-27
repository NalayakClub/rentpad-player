import QtQuick
import org.streetpea.chiaking
import rentpad.player
import "."

Page {
    id: page
    title: "Settings"
    onBack: root.closeDialog()
    readonly property bool signedIn: Chiaki.settings.psnRefreshToken !== ""
    property bool confirmOut: false

    Setting {
        name: "Picture"
        about: Chiaki.settings.resolutionRemotePS5 >= 4 ? "1080p. Needs a steady 15 Mbps or more." : Chiaki.settings.resolutionRemotePS5 === 3 ? "720p. The safe choice for most homes." : "540p. For slow or shared internet."
        Pick {
            value: Chiaki.settings.resolutionRemotePS5
            options: [{ value: 2, label: "Light" }, { value: 3, label: "Smooth" }, { value: 4, label: "Sharp" }]
            onPicked: (v) => { Chiaki.settings.resolutionRemotePS5 = v; Chiaki.settings.resolutionLocalPS5 = v; Chiaki.settings.bitrateRemotePS5 = 0; }
        }
    }
    Setting { name: "Start in full screen"; about: "F11 switches any time"; Switch { label: "Start in full screen"; checked: Chiaki.settings.windowType === 3; onToggled: (v) => Chiaki.settings.windowType = v ? 3 : 2 } }
    Setting { name: "Volume"; Slide { width: 260; label: "Volume"; from: 0; to: 128; step: 8; value: Chiaki.settings.audioVolume; onMoved: (v) => Chiaki.settings.audioVolume = Math.round(v) } }
    Setting { name: "Start with my mic on"; about: "Others in the game can hear you"; Switch { label: "Start with my mic on"; checked: Chiaki.settings.startMicUnmuted; onToggled: (v) => Chiaki.settings.startMicUnmuted = v } }
    Setting { name: "Fewer animations"; about: RentPad.lightPc ? "Keeps the app quick. Best left on for this PC." : "Keeps the screens still"; Switch { label: "Fewer animations"; checked: RentPad.reduceMotion; onToggled: (v) => RentPad.reduceMotion = v } }
    Setting {
        name: "RentPad account"
        about: RentPad.linked ? (RentPad.accountName ? "Connected as " + RentPad.accountName : "Connected") + ". Your bookings show up in the app." : RentPad.linking ? "Say yes in your browser" : "Not connected. Connect it to see your bookings here."
        Row {
            spacing: 8
            Btn { size: 15; visible: !RentPad.linked; text: RentPad.linking ? "Open the browser again" : "Connect"; onClicked: RentPad.connectAccount() }
            Btn { size: 15; visible: RentPad.linked; text: "Disconnect"; onClicked: RentPad.disconnectAccount() }
        }
    }
    Setting {
        name: "PlayStation account"
        about: page.confirmOut ? "Sign out on this PC? You’ll need to sign in again to play." : page.signedIn ? "Signed in. It’s kept on this PC only and never sent to RentPad." : "Not signed in"
        Row {
            spacing: 8
            Btn { size: 15; visible: !page.signedIn; text: "Sign in"; onClicked: root.showPSNTokenDialog("", false) }
            Btn { size: 15; visible: page.confirmOut; text: "Stay"; onClicked: page.confirmOut = false }
            Btn {
                size: 15; visible: page.signedIn; danger: page.confirmOut; text: "Sign out"
                onClicked: {
                    if (!page.confirmOut) { page.confirmOut = true; return; }
                    page.confirmOut = false;
                    Chiaki.settings.psnRefreshToken = "";
                    Chiaki.settings.psnAuthToken = "";
                    Chiaki.settings.psnAuthTokenExpiry = "";
                    Chiaki.settings.psnAccountId = "";
                }
            }
        }
    }
    Setting {
        name: "PC check"
        about: ({ good: "This PC is ready", warn: "This PC can play, with a tip", bad: "Something needs fixing" })[RentPad.check.verdict] || "Tries this PC’s graphics, video and internet"
        Btn { size: 15; text: "Check this PC"; onClicked: root.showPcCheck() }
    }
    Setting { name: "Advanced"; about: "Codecs, bitrate, controller mapping and more, from the engine underneath"; Btn { size: 15; text: "Open"; onClicked: root.showSettingsDialog() } }
    Setting {
        name: "Credits"
        about: "RentPad Player " + RentPad.version + ", © 2026 RentPad and the chiaki-ng contributors. Built on chiaki-ng by Street Pea and Chiaki by Florian Märkl. Keyboard and mouse aiming, and sign-in improvements, come from their contributors. Barlow typeface by Jeremy Tribby, OFL. Free software under the AGPL-3.0 licence, with no warranty. The licence is in the app’s LICENSES folder. Not made, approved or supported by Sony. PlayStation and PS5 are trademarks of Sony Interactive Entertainment."
    }
}
