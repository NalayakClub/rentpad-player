import QtQuick
import rentpad.player
import "."

// One paid session from the player's RentPad account.
Rectangle {
    id: row
    required property var modelData
    property bool roomy: false
    signal opened()
    height: words.height + (roomy ? 34 : 22)
    radius: 18
    color: modelData.current ? Theme.panelHigh : "#b317122a"
    border.color: modelData.current ? Theme.pink : Theme.line
    Column {
        id: words
        anchors { left: parent.left; leftMargin: 20; right: open.left; rightMargin: 14; verticalCenter: parent.verticalCenter }
        spacing: 2
        Txt { width: parent.width; font.pixelSize: row.roomy ? 19 : 17; font.weight: Font.DemiBold; wrapMode: Text.NoWrap; elide: Text.ElideRight; text: row.modelData.game || "Your session" }
        Txt { width: parent.width; font.pixelSize: 15; color: row.modelData.live ? Theme.green : Theme.muted; wrapMode: Text.NoWrap; elide: Text.ElideRight
            text: (row.modelData.live ? "On now, " : row.modelData.day + ", ") + row.modelData.time + (row.modelData.host ? "  ·  " + row.modelData.host + "’s PS5" : "") }
    }
    Btn {
        id: open
        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        size: 15
        kind: row.modelData.live && !row.modelData.current ? "solid" : "soft"
        text: row.modelData.current ? "Open" : row.modelData.live ? "Play" : "Show"
        onClicked: { if (!row.modelData.current) RentPad.openBooking(row.modelData.id); row.opened(); }
    }
}
