import QtQuick
import rentpad.player
import "."

// Checks graphics, video and internet, shown on the screen of a drawn monitor while light sweeps
// over it. The first start opens here by itself. It's advice: playing is never blocked.
FocusScope {
    id: page
    readonly property var check: RentPad.check
    readonly property bool busy: !check.finished
    readonly property string verdict: check.finished ? check.verdict : ""
    readonly property color mood: verdict === "good" ? Theme.green : verdict === "warn" ? Theme.amber : verdict === "bad" ? Theme.pink : Theme.purple

    function leave() {
        if (busy && check.due)
            check.skip();
        else
            check.cancel();
        root.showMainView();
    }
    Keys.onEscapePressed: leave()
    Component.onDestruction: check.cancel()
    // Let the screen arrive before the work starts
    Timer { interval: 700; running: true; onTriggered: if (!page.check.finished) page.check.start() }

    Backdrop { anchors.fill: parent; energy: page.busy ? 0.8 : 0.3 }
    Logo { x: 36; y: 26; size: 34 }

    Row {
        anchors.centerIn: parent
        width: Math.min(parent.width - 90, 1080)
        spacing: 50

        Rise {
            width: parent.width * 0.4
            height: words.height
            anchors.verticalCenter: parent.verticalCenter
            Column {
                id: words
                width: parent.width
                spacing: 16
                Txt {
                    width: parent.width; heading: true; font.pixelSize: 60; lineHeight: 0.92
                    text: page.busy ? "Checking your PC" : page.verdict === "good" ? "Your PC is ready" : page.verdict === "warn" ? "Your PC can play" : "Something to fix"
                }
                Txt {
                    width: parent.width; font.pixelSize: 18; lineHeight: 1.25; color: Theme.muted
                    text: page.busy ? "So nothing gets in the way once your time starts. It takes under a minute and up to 25 MB of data."
                        : page.check.needsRestart ? "The app found a better way to draw on this PC. Restart it once to start using it."
                        : page.verdict === "good" ? "Graphics, video and internet all passed."
                        : page.verdict === "warn" ? "Follow the tip on the right for the best game."
                        : "The screen on the right says what to do. You can still try to play."
                }
                Txt {
                    width: parent.width; font.pixelSize: 16; lineHeight: 1.2; color: Theme.faint
                    visible: !page.busy && RentPad.lightPc && RentPad.reduceMotion
                    text: "Animations are off to keep the app quick on this PC. You can turn them on in Settings."
                }
                Item { width: 1; height: 6 }
                Row {
                    spacing: 10
                    Btn {
                        kind: page.busy ? "soft" : "solid"; size: page.busy ? 16 : 20; focus: true
                        text: page.busy ? "Skip for now" : page.check.needsRestart ? "Restart the app" : "Continue"
                        onClicked: page.check.needsRestart && !page.busy ? RentPad.restartApp() : page.leave()
                    }
                    Btn { visible: !page.busy; anchors.verticalCenter: parent.verticalCenter; kind: "bare"; size: 16; text: "Check again"; onClicked: page.check.start() }
                }
            }
        }

        // The monitor
        Rise {
            order: 1
            width: parent.width * 0.6 - 50
            height: glass.height + 74
            anchors.verticalCenter: parent.verticalCenter
            Image { anchors.centerIn: glass; width: glass.width * 1.5; height: width; source: page.verdict === "bad" ? "qrc:/rentpad/glow-pink.png" : "qrc:/rentpad/glow-purple.png"; opacity: 0.4 }
            Rectangle { anchors { top: glass.bottom; horizontalCenter: glass.horizontalCenter } width: 76; height: 46; color: Theme.panel; border.width: 2; border.color: Theme.line }
            Rectangle { anchors { top: glass.bottom; topMargin: 42; horizontalCenter: glass.horizontalCenter } width: 230; height: 12; radius: 6; color: Theme.panelHigh; border.width: 2; border.color: Theme.line }
            Rectangle {
                id: glass
                width: parent.width
                height: rows.height + 56
                radius: 30
                color: "#f20e0a1c"
                border.width: 4
                border.color: page.mood
                Behavior on border.color { ColorAnimation { duration: Theme.slow } }

                Item {
                    anchors { fill: parent; margins: 6 }
                    clip: true
                    Rectangle {
                        id: beam
                        property real at: 0
                        visible: page.busy && Theme.motion
                        width: parent.width; height: 130
                        y: -height + (parent.height + height) * at
                        gradient: Gradient {
                            GradientStop { position: 0; color: "#009b5cff" }
                            GradientStop { position: 0.96; color: "#2eff3d7e" }
                            GradientStop { position: 0.97; color: "#c8ff8a3c" }
                            GradientStop { position: 1; color: "#c8ff3d7e" }
                        }
                        NumberAnimation on at { running: beam.visible; loops: Animation.Infinite; from: 0; to: 1; duration: 2300; easing.type: Easing.InOutSine }
                    }
                }

                Column {
                    id: rows
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 28 }
                    spacing: 22
                    Repeater {
                        model: [
                            { name: "Graphics", key: "graphics" },
                            { name: "Video", key: "video" },
                            { name: "Internet", key: "internet" }
                        ]
                        Item {
                            id: line
                            required property var modelData
                            readonly property var card: page.check[modelData.key]
                            readonly property string status: card.status
                            readonly property color tint: status === "good" ? Theme.green : status === "warn" ? Theme.amber : status === "bad" ? Theme.pink : status === "run" ? Theme.purple : Theme.line
                            width: parent.width
                            height: Math.max(54, facts.height)
                            opacity: status === "wait" ? 0.5 : 1
                            Behavior on opacity { NumberAnimation { duration: Theme.medium } }
                            Rectangle {
                                id: badge
                                width: 54; height: 54; radius: 18
                                color: line.status === "good" ? Theme.green : "transparent"
                                border.width: 3
                                border.color: line.tint
                                scale: 1
                                Behavior on color { ColorAnimation { duration: Theme.medium } }
                                Behavior on border.color { ColorAnimation { duration: Theme.medium } }
                                onColorChanged: if (line.status === "good" && Theme.motion) pop.restart()
                                SequentialAnimation { id: pop; NumberAnimation { target: badge; property: "scale"; to: 1.18; duration: 130 } NumberAnimation { target: badge; property: "scale"; to: 1; duration: 260; easing.type: Easing.OutBack } }
                                Tick { anchors.centerIn: parent; scale: 1.7; visible: line.status === "good" }
                                Txt { anchors.centerIn: parent; heading: true; font.pixelSize: 34; color: line.tint; visible: line.status === "warn" || line.status === "bad"; text: "!" }
                                Mark {
                                    anchors.centerIn: parent; width: 20; height: 20
                                    tint: line.status === "run" ? Theme.pink : Theme.faint
                                    visible: line.status === "run" || line.status === "wait"
                                    SequentialAnimation on scale {
                                        running: line.status === "run" && Theme.motion
                                        loops: Animation.Infinite; alwaysRunToEnd: true
                                        NumberAnimation { to: 1.35; duration: 420; easing.type: Easing.InOutSine }
                                        NumberAnimation { to: 1; duration: 420; easing.type: Easing.InOutSine }
                                    }
                                }
                            }
                            Column {
                                id: facts
                                anchors { left: badge.right; leftMargin: 20; right: parent.right; verticalCenter: parent.verticalCenter }
                                spacing: 2
                                Txt { width: parent.width; heading: true; font.pixelSize: 28; text: line.modelData.name }
                                Txt { width: parent.width; font.pixelSize: 16; color: Theme.muted; visible: text; text: line.card.text }
                                Txt { width: parent.width; font.pixelSize: 16; lineHeight: 1.15; color: line.status === "good" ? Theme.muted : line.tint; visible: text; text: line.card.help }
                            }
                        }
                    }
                }
            }
        }
    }
}
