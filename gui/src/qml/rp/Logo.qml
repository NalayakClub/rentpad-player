import QtQuick

// The RentPad Player name with its mark, drawn to match the logo on rentpad.in.
Image {
    property int size: 32
    height: size
    width: implicitHeight > 0 ? size * implicitWidth / implicitHeight : 0
    source: "qrc:/rentpad/lockup.svg"
    sourceSize.height: size * 2
    Accessible.role: Accessible.StaticText
    Accessible.name: "RentPad Player"
}
