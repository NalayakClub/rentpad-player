pragma Singleton
import QtQuick
import rentpad.player

// RentPad Player's look: the site's night purple with its pink play button as the light source.
QtObject {
    readonly property color bg: "#0a0812"
    readonly property color panel: "#17122a"
    readonly property color panelHigh: "#211a3c"
    readonly property color line: "#2e2650"
    readonly property color ink: "#f6f2ff"
    readonly property color muted: "#b9b0d4"
    readonly property color faint: "#8d84ad"
    readonly property color orange: "#ff8a3c"
    readonly property color pink: "#ff3d7e"
    readonly property color purple: "#9b5cff"
    readonly property color green: "#3ddc97"
    readonly property color amber: "#ffb648"

    readonly property bool motion: !RentPad.reduceMotion
    // A few seconds after the last click: what only moves for looks stops, and so does the drawing
    readonly property bool resting: RentPad.resting
    readonly property int quick: motion ? 160 : 0
    readonly property int medium: motion ? 320 : 0
    readonly property int slow: motion ? 620 : 0

    readonly property string display: displayBold.name
    readonly property string body: bodyMedium.name

    property FontLoader displayBold: FontLoader { source: "qrc:/rentpad/fonts/RentPadDisplay-Bold.ttf" }
    property FontLoader displaySemi: FontLoader { source: "qrc:/rentpad/fonts/RentPadDisplay-SemiBold.ttf" }
    property FontLoader bodyMedium: FontLoader { source: "qrc:/rentpad/fonts/Barlow-Medium.ttf" }
    property FontLoader bodySemi: FontLoader { source: "qrc:/rentpad/fonts/Barlow-SemiBold.ttf" }
    property FontLoader bodyBold: FontLoader { source: "qrc:/rentpad/fonts/Barlow-Bold.ttf" }

    // 3725 -> "1:02:05", 65 -> "1:05"
    function clock(total) {
        const s = Math.max(0, total), h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), sec = s % 60;
        const two = (n) => String(n).padStart(2, "0");
        return h ? h + ":" + two(m) + ":" + two(sec) : m + ":" + two(sec);
    }
    function spoken(total) {
        const m = Math.ceil(total / 60);
        if (m >= 1440) return Math.floor(m / 1440) + "d " + Math.floor(m % 1440 / 60) + "h";
        if (m >= 60) return Math.floor(m / 60) + "h " + (m % 60) + "m";
        return m + " min";
    }
}
