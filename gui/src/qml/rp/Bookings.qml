import QtQuick
import rentpad.player
import "."

// The player's paid sessions, from their RentPad account.
Page {
    id: page
    title: "My bookings"
    intro: RentPad.linked ? (RentPad.accountName ? "Connected to RentPad as " + RentPad.accountName + "." : "Connected to RentPad.") + " The next one opens by itself an hour before it starts."
        : "Connect your RentPad account and your bookings show up here. You say yes in your browser, so you never type your password in this app."
    onBack: root.closeDialog()
    Component.onCompleted: RentPad.refreshBookings()

    Txt { width: parent.width; visible: text; color: Theme.amber; font.pixelSize: 16; text: RentPad.accountProblem }

    Repeater {
        model: RentPad.bookings
        BookingRow { width: parent.width; roomy: true; onOpened: root.showMainView() }
    }
    Txt { width: parent.width; visible: RentPad.linked && !RentPad.bookings.length && !RentPad.accountProblem; font.pixelSize: 18; text: "No paid sessions coming up. Once a host accepts and you’ve paid, it shows up here." }
    Txt { width: parent.width; visible: RentPad.linking; font.pixelSize: 18; text: "Waiting for you to say yes in your browser…" }
    Row {
        spacing: 10
        Btn { visible: !RentPad.linked; kind: "solid"; text: RentPad.linking ? "Open the browser again" : "Connect RentPad"; onClicked: RentPad.connectAccount() }
        Btn { visible: RentPad.linking; text: "Cancel"; onClicked: RentPad.disconnectAccount() }
        Btn { visible: RentPad.linked; kind: "solid"; text: "Book a PS5"; onClicked: RentPad.openSite("/browse") }
        Btn { visible: RentPad.linked; text: "Requests and chats on rentpad.in"; onClicked: RentPad.openSite("/bookings") }
        Btn { visible: RentPad.linked; kind: "bare"; text: "Disconnect"; onClicked: RentPad.disconnectAccount() }
    }
}
