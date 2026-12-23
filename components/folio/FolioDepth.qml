pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Depth: a corridor of frames. A few words at a time come past the viewer, fill
// the page, and are carried off into the distance by the next. Fast words come
// more at a time, so there is always time to read them.
FolioScene {
    id: scene
    readonly property var ems: words.map(word => page.room("heavy", word))
    readonly property var parts: Folio.spells(words, ems, 1, 11)
    // How far down the corridor we are, in pieces.
    property real depth: parts.filter(part => part.first < scene.sung).length - 1
    Behavior on depth { enabled: Appearance.animationsEnabled; SpringAnimation { spring: 3; damping: 0.32; epsilon: 0.002 } }
    readonly property real ease: 0.45
    leaveDuration: 420

    // The frame on the page; the word in it is what a dive goes through.
    function gate(): var {
        const w = width * 0.98 * 0.66, h = height * 0.96 * 0.66;
        return { x: (width - w) / 2, y: height * 0.62 - h * 0.64 - 0.34 * height * 0.18, w: w, h: h,
                 angle: 0, radius: 0, ink: 2 / Math.min(w, h), alpha: 0.5 };
    }
    function arrival(): var { return gate(); }
    function departure(): var { return gate(); }
    function gaze(): var { return { x: width / 2, y: height * 0.62 }; }
    opacity: 1 - leaveT

    Item {
        id: corridor
        anchors.fill: parent
        // The way out is forwards.
        scale: 1 + scene.leaveT * 1.4

        Repeater {
            model: 6

            Rectangle {
                required property int index
                // Frames slide one place back with every word, then start again.
                readonly property real place: index - 1 + (scene.depth - Math.floor(scene.depth))
                readonly property real k: Math.pow(0.66, place)
                width: scene.width * 0.98 * k
                height: scene.height * 0.96 * k
                x: (scene.width - width) / 2
                y: scene.height * 0.62 - height * 0.64 - (1 - k) * scene.height * 0.18
                color: "transparent"
                border.color: scene.ink
                border.width: 1
                antialiasing: true
                opacity: 0.32 * Math.min(1, Math.max(0, place + 1)) * Math.min(1, (6 - index) / 3)
            }
        }

        Repeater {
            id: pieces
            model: scene.parts

            Item {
                id: piece
                required property var modelData
                required property int index
                // Behind us below 0, on the page at 0, receding above it.
                readonly property real d: scene.depth - index
                readonly property var layout: Folio.fit(scene.ems.slice(modelData.first, modelData.last + 1),
                    scene.width * scene.page.fill * 0.86, scene.height * 0.5, {
                        gap: 0.28, lead: 1.0, maxSize: scene.height * 0.32 * scene.page.textScale, center: true, rtl: Folio.isRtl(scene.words)
                    })
                width: layout.width
                height: layout.height
                x: (scene.width - width) / 2
                // Where it goes once it is passed: clear above the one after it.
                readonly property real above: scene.height * 0.57 - (pieces.itemAt(index + 1)?.height ?? height) / 2 - height * scene.ease / 2
                y: (d > 0 ? above + (scene.height * 0.62 - above) * Math.pow(0.12, d) - scene.height * 0.1 * Math.max(0, d - 1)
                    : scene.height * (0.62 - d * 0.4)) - height / 2
                scale: d > 0 ? Math.pow(scene.ease, d) : 1 - d * 1.5
                visible: d > -1 && d < 2
                opacity: d > 1 ? Math.max(0, 0.5 - 2 * (d - 1)) : d > 0 ? Math.min(1, 1 - 0.5 * d) : Math.max(0, 1 + d * 2.4)

                Repeater {
                    model: scene.words.slice(piece.modelData.first, piece.modelData.last + 1)
                    FolioText {
                        id: word
                        required property var modelData
                        required property int index
                        readonly property int place: piece.modelData.first + index
                        readonly property var spot: piece.layout.words[index] ?? scene.nowhere
                        page: scene.page
                        face: "heavy"
                        text: page.shape("heavy", modelData.text)
                        size: spot.size
                        x: spot.x
                        y: spot.y
                        width: spot.w
                        height: spot.h
                        horizontalAlignment: Text.AlignHCenter
                        spread: 0.5
                        transform: [word.acting, sway]
                        FolioSway {
                            id: sway
                            page: scene.page; seed: word.place; size: word.size
                            w: word.width; h: word.height; landed: true; drift: 0.7
                        }
                        sungWord: modelData
                        tone: scene.ink
                        // All there to be read; each lights up on its beat.
                        opacity: place < scene.sung ? 1 : 0.3
                        Behavior on opacity { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 160 } }
                    }
                }
            }
        }
    }
}
