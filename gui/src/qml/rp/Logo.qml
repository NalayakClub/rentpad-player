import QtQuick
import "."

Row {
    property int size: 32
    spacing: size * 0.34
    Image { width: parent.size; height: parent.size; sourceSize: Qt.size(width * 2, height * 2); source: "qrc:/rentpad/logo.svg"; anchors.verticalCenter: parent.verticalCenter }
    Txt { heading: true; text: "RentPad"; font.pixelSize: parent.size * 0.94; wrapMode: Text.NoWrap; anchors.verticalCenter: parent.verticalCenter }
    Txt { heading: true; text: "Player"; font.pixelSize: parent.size * 0.94; color: Theme.pink; wrapMode: Text.NoWrap; anchors.verticalCenter: parent.verticalCenter; leftPadding: -parent.size * 0.16 }
}
