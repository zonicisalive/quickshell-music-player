pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Slices: every word is cut into strips that shoot in from opposite sides and
// lock together, and pull apart again at the end.
FolioScene {
    id: scene
    readonly property int cuts: 4
    layout: Folio.fit(
        words.map(word => page.room("heavy", word)),
        width * page.fill * 0.96, height * page.fill * 0.86,
        { gap: 0.28, lead: 1.02, center: true, rtl: Folio.isRtl(words), maxSize: height * 0.4 * page.textScale })
    leaveDuration: 340

    Item {
        anchors.centerIn: parent
        width: scene.layout.width
        height: scene.layout.height

        FolioAhead { host: scene;  }
        Repeater {
            model: scene.words

            Item {
                id: word
                required property var modelData
                required property int index
                readonly property var spot: scene.layout.words[index] ?? scene.nowhere
                property real t: index < scene.sung ? 1 : 0
                Behavior on t { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 380 - 160 * scene.quick; easing.type: Easing.OutExpo } }
                x: spot.x
                y: spot.y
                width: spot.w
                height: spot.h
                transform: FolioSway {
                    page: scene.page; seed: word.index; size: word.spot.size
                    w: word.width; h: word.height; landed: word.index < scene.sung; rise: 0.4
                }
                opacity: Math.min(1, t * 3) * (1 - Math.max(0, scene.leaveT * 2 - 1))

                Repeater {
                    model: scene.cuts

                    Item {
                        id: strip
                        required property int index
                        readonly property int side: (index + word.index) % 2 ? 1 : -1
                        readonly property real reach: scene.width * (0.18 + 0.3 * Folio.noise(word.index, index)) * (1 - 0.75 * scene.quick)
                        // Whole pixels, so the strips close without a seam.
                        // The outer two reach past the word, for scripts whose
                        // marks stand clear of the letters.
                        readonly property real spare: Math.round(word.height * 0.4)
                        y: index === 0 ? -spare : Math.round(word.height * index / scene.cuts)
                        height: Math.round(word.height * (index + 1) / scene.cuts) - y
                            + (index === scene.cuts - 1 ? spare : 0)
                        width: word.width
                        x: side * reach * (1 - word.t) - side * reach * 1.6 * scene.leaveT
                        clip: true

                        FolioText {
                            page: scene.page
                            face: "heavy"
                            size: word.spot.size
                            text: scene.page.shape("heavy", word.modelData.text)
                            y: -strip.y
                            height: word.height
                            sungWord: word.modelData
                            tone: scene.ink
                        }
                    }
                }
            }
        }
    }
}
