pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Board: a departures board. Every letter has a flap of its own, which rattles
// through a few others before it stops at the right one.
FolioScene {
    id: scene
    readonly property var spelled: words.map(word => Folio.letters(page.shape("heavy", word.text)))
    // All flaps are as wide as the widest letter needs.
    readonly property real cell: {
        let most = 0.62;
        for (const word of scene.spelled) {
            for (const letter of word)
                most = Math.max(most, Math.min(0.96, scene.page.em("heavy", letter) + 0.12));
        }
        return most;
    }
    // A joined-up word is all on one flap.
    readonly property var ems: spelled.map(word => word.length === 1
        ? Math.max(cell, page.em("heavy", word[0]) + 0.2) : word.length * cell)
    layout: Folio.fit(ems, width * page.fill * 1.04, height * page.fill * 0.94,
        { gap: cell * 0.6, lead: 1.32, center: true, rtl: Folio.isRtl(words), maxSize: height * 0.26 * page.textScale })
    // What the flaps rattle through; in other scripts, the line's own letters.
    readonly property var rattle: words.some(word => /[^\u0000-\u024f\u2000-\u206f]/.test(word.text))
        ? [].concat(...spelled) : Array.from("ABCDEFGHKLMNOPRSTUVXYZ0123456789")
    leaveDuration: 520

    property real enter: Appearance.animationsEnabled ? 0 : 1
    NumberAnimation on enter { running: Appearance.animationsEnabled; from: 0; to: 1; duration: 420; easing.type: Easing.OutCubic }

    Item {
        anchors.centerIn: parent
        width: scene.layout.width
        height: scene.layout.height

        Repeater {
            model: scene.words

            Item {
                id: word
                required property var modelData
                required property int index
                readonly property var spot: scene.layout.words[index] ?? scene.nowhere
                readonly property var letters: scene.spelled[index] ?? []
                readonly property bool lit: index < scene.sung
                x: spot.x
                y: spot.y
                width: spot.w
                height: spot.h
                transform: FolioSway {
                    page: scene.page; seed: word.index; size: word.spot.size
                    w: word.width; h: word.height; landed: true; drift: 0.6
                }

                Repeater {
                    model: word.letters

                    Item {
                        id: flap
                        required property string modelData
                        required property int index
                        readonly property int count: word.letters.length
                        readonly property int turns: Appearance.animationsEnabled ? 2 + Math.floor(Folio.noise(word.index * 17 + scene.lineIndex, index) * 3) : 0
                        // Flips made so far, out of `turns` and the last one.
                        property real run: 0
                        readonly property bool lit: word.lit
                        onLitChanged: if (lit) spin.start()
                        Component.onCompleted: {
                            // Sung already when the page was opened here.
                            if (lit && (scene.sung > word.index + 1 || !Appearance.animationsEnabled))
                                run = turns + 1;
                            else if (lit)
                                spin.start();
                        }
                        SequentialAnimation {
                            id: spin
                            PauseAnimation { duration: flap.index * 24 }
                            NumberAnimation { target: flap; property: "run"; to: flap.turns + 1; duration: 62 * (flap.turns + 1); easing.type: Easing.OutQuad }
                        }
                        // Clears again in a wave across the board.
                        readonly property real gone: Math.max(0, Math.min(1, scene.leaveT * 2.4 - 1.4 * (word.x + x) / Math.max(1, scene.layout.width)))
                        readonly property int face: Math.floor(run + 0.5)
                        readonly property string shown: face <= 0 || gone >= 0.5 ? ""
                            : face > turns ? modelData : scene.rattle[Math.floor(Folio.noise(word.index * 31 + index, face) * scene.rattle.length)]
                        // Edge on half way through a flip.
                        readonly property real tilt: gone > 0 ? Math.abs(Math.cos(gone * Math.PI)) : Math.abs(Math.cos(run * Math.PI))

                        readonly property real step: word.width / Math.max(1, count)
                        x: scene.layout && Folio.isRtl(scene.words) ? word.width - (index + 1) * step : index * step
                        width: step
                        height: word.height

                        Rectangle {
                            anchors.fill: parent
                            anchors.leftMargin: word.spot.size * 0.035
                            anchors.rightMargin: word.spot.size * 0.035
                            anchors.topMargin: word.spot.size * 0.07
                            anchors.bottomMargin: word.spot.size * 0.07
                            radius: word.spot.size * 0.12
                            antialiasing: true
                            color: scene.ink
                            opacity: 0.08 * scene.enter * (1 - scene.leaveT)
                        }
                        Item {
                            anchors.fill: parent
                            visible: flap.shown !== ""
                            transform: Scale { origin.y: flap.height / 2; yScale: Math.max(0.02, flap.tilt); origin.x: flap.width / 2
                                // A wide letter is narrowed to its flap.
                                xScale: Math.min(1, 0.88 * flap.width / Math.max(1, letter.implicitWidth)) }
                            FolioText {
                                id: letter
                                page: scene.page
                                face: "heavy"
                                size: word.spot.size
                                text: flap.shown
                                width: flap.width
                                height: flap.height
                                horizontalAlignment: Text.AlignHCenter
                                tone: word.modelData.key && flap.face > flap.turns ? scene.page.accentFor(scene.ink) : scene.ink
                                opacity: flap.face > flap.turns ? 1 : 0.6
                            }
                        }
                        // The hinge.
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width - word.spot.size * 0.07
                            height: Math.max(1, word.spot.size * 0.018)
                            color: scene.paper
                            opacity: 0.75 * scene.enter * (1 - scene.leaveT)
                        }
                    }
                }
            }
        }
    }
}
