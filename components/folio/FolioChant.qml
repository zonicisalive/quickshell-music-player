pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Chant: the line runs past in endless rows, each against the next, while a
// band across the middle calls it out word by word.
FolioScene {
    id: scene
    readonly property string line: words.map(word => page.shape("heavy", word.text)).join(" ")
    readonly property real lean: (Folio.noise(lineIndex, 2) < 0.5 ? -1 : 1) * 7
    layout: Folio.fit(
        words.map(word => page.room("heavy", word)),
        width * page.fill * 0.94, height * page.fill * 0.52,
        { gap: 0.3, lead: 1.08, center: true, rtl: Folio.isRtl(words), maxSize: height * 0.3 * page.textScale })
    // The band and the rows open together, and shut again.
    property real open: 0
    NumberAnimation on open { from: 0; to: 1; duration: Appearance.animationsEnabled ? 380 : 0; easing.type: Easing.OutQuint }
    readonly property real shown: open * (1 - leaveT)
    leaveDuration: 300

    function strip(): var {
        const h = layout.height + layout.size * 0.5;
        return { x: (width - sheet.width) / 2, y: (height - h) / 2, w: sheet.width, h: h,
                 angle: lean, radius: 0, ink: 1, alpha: 1 };
    }
    function arrival(): var { return strip(); }
    function departure(): var { return strip(); }

    Item {
        id: sheet
        anchors.centerIn: parent
        // Big enough to cover the page's corners once tilted.
        width: scene.width * 1.12 + scene.height * 0.25
        height: scene.height * 1.1 + scene.width * 0.25
        rotation: scene.lean
        // One for all the rows, each other one going the other way.
        property real run: 0
        NumberAnimation on run {
            running: Appearance.animationsEnabled
            loops: Animation.Infinite
            from: 0; to: 1
            // The same speed whatever the line's length.
            duration: Math.max(1500, rows.repeatWidth / rows.size * 520)
        }

        Repeater {
            id: rows
            readonly property real size: Math.max(16, scene.height * 0.13)
            readonly property real repeatWidth: Math.max(size, (scene.page.em("heavy", scene.line) + 0.6) * size)
            model: Math.ceil(sheet.height / (size * 1.12))

            Item {
                id: row
                required property int index
                y: index * rows.size * 1.12
                width: sheet.width
                height: rows.size * 1.12
                opacity: 0.15 * scene.shown

                Row {
                    id: strip
                    x: -rows.repeatWidth * (row.index % 2 ? 1 - sheet.run : sheet.run)
                    Repeater {
                        model: Math.ceil(sheet.width / rows.repeatWidth) + 1
                        FolioText {
                            page: scene.page
                            face: "heavy"
                            size: rows.size
                            text: scene.line
                            width: rows.repeatWidth
                            height: row.height
                            tone: scene.ink
                        }
                    }
                }
            }
        }

        Rectangle {
            id: band
            anchors.centerIn: parent
            width: parent.width
            height: (scene.layout.height + scene.layout.size * 0.5) * (scene.awaiting ? 1 : scene.shown)
            color: scene.awaiting ? "transparent" : scene.ink
            clip: true

            Item {
                anchors.centerIn: parent
                width: scene.layout.width
                height: scene.layout.height

                FolioAhead { host: scene; tone: scene.paper }
                Repeater {
                    model: scene.words

                    // A window the word rises into.
                    Item {
                        id: word
                        required property var modelData
                        required property int index
                        readonly property var spot: scene.layout.words[index] ?? scene.nowhere
                        property real t: index < scene.sung ? 1 : 0
                        Behavior on t { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 280; easing.type: Easing.OutQuart } }
                        x: spot.x
                        y: spot.y
                        width: spot.w
                        height: spot.h
                        transform: FolioSway {
                            page: scene.page; seed: word.index; size: word.spot.size
                            w: word.width; h: word.height; landed: word.index < scene.sung; rise: 0.6; drift: 0.8
                        }
                        clip: t < 1
                        visible: t > 0

                        FolioText {
                            page: scene.page
                            face: "heavy"
                            size: word.spot.size
                            text: scene.page.shape("heavy", word.modelData.text)
                            y: word.height * (1 - word.t) * (1 - 0.6 * scene.quick) * (word.index % 2 ? -1 : 1)
                            height: word.height
                            sungWord: word.modelData
                            tone: scene.paper
                        }
                    }
                }
            }
        }
    }
}
