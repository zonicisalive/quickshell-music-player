pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Drum: for lines that come thick and fast. They are printed round a cylinder,
// the one being sung in front with the next already coming up below it, and the
// drum rolls on a notch as each is over. Words punch in where they stand.
FolioScene {
    id: scene
    // The line in front, and the last one of the section.
    property int at: lineIndex
    readonly property int section: page.sceneFor(lineIndex).section
    readonly property int first: Math.max(0, lineIndex - 1)
    readonly property int last: {
        let i = lineIndex;
        while (i + 1 < page.lines.length && page.sceneFor(i + 1).section === section)
            i++;
        return Math.min(page.lines.length - 1, i + 1);
    }
    property real roll: at
    Behavior on roll { enabled: Appearance.animationsEnabled; SpringAnimation { spring: 5; damping: 0.42; epsilon: 0.001 } }

    // It comes in and goes out rolling, one notch.
    property real open: Appearance.animationsEnabled ? 0 : 1
    NumberAnimation on open { running: Appearance.animationsEnabled; from: 0; to: 1; duration: 340; easing.type: Easing.OutCubic }
    leaveDuration: 260
    readonly property real spun: roll - (1 - open) * 0.6 + leaveT * 0.8

    function accepts(index: int): bool {
        return !leaving && index === at + 1 && page.sceneFor(index).section === section;
    }
    function add(index: int, words: var): void {
        scene.at = index;
        scene.words = words;
    }

    readonly property real lean: (Folio.noise(section, 3) < 0.5 ? -1 : 1) * 3
    readonly property real radius: height * 0.66
    readonly property real notch: 0.82

    // The window the drum is seen through at the front. It can be another scene's
    // block, and go on to be one.
    shapeTone: scene.at % 2 ? scene.page.accentFor(scene.ink) : scene.ink
    function band(): var {
        const w = scene.width * 1.3, h = scene.height * 0.5;
        return { x: (scene.width - w) / 2, y: (scene.height - h) / 2, w: w, h: h, angle: lean, radius: 0, ink: 1, alpha: 1 };
    }
    function arrival(): var { return band(); }
    function departure(): var { return band(); }
    property bool handed: false
    onAwaitingChanged: if (awaiting) handed = true
    Rectangle {
        visible: !scene.awaiting
        anchors.centerIn: parent
        width: scene.width * 1.3
        height: scene.height * 0.5 * (scene.handed ? 1 : scene.open) * (1 - scene.leaveT)
        rotation: scene.lean
        color: scene.shapeTone
        Behavior on color { enabled: Appearance.animationsEnabled; ColorAnimation { duration: 200 } }
        antialiasing: true
    }

    Repeater {
        model: scene.last - scene.first + 1

        Item {
            id: face
            required property int index
            readonly property int line: scene.first + index
            readonly property real off: line - scene.spun
            readonly property real turn: Math.max(-1.5, Math.min(1.5, off * scene.notch))
            // Nearer the edge of the drum it is further away and seen from the side.
            readonly property real depth: 1 / (1 + (1 - Math.cos(turn)) * 0.7)
            readonly property bool near: Math.abs(off) < 1.7
            width: scene.width
            height: scene.height
            visible: near
            rotation: scene.lean
            opacity: Math.max(0, 1 - Math.pow(Math.abs(off) / 1.6, 2)) * scene.open * (1 - scene.leaveT)
            transform: [
                Scale { origin.x: face.width / 2; origin.y: face.height / 2; xScale: face.depth; yScale: face.depth * Math.max(0.05, Math.cos(face.turn)) },
                Translate { y: Math.sin(face.turn) * scene.radius * face.depth }
            ]

            Loader {
                anchors.fill: parent
                active: Math.abs(face.line - scene.at) <= 2
                sourceComponent: lineComponent
            }

            Component {
                id: lineComponent

                Item {
                    id: sheet
                    readonly property var words: scene.page.wordsFor(face.line)
                    readonly property bool current: face.line === scene.at
                    readonly property int sung: face.line < scene.at ? words.length : current ? scene.sung : 0
                    readonly property var layout: Folio.fit(
                        words.map(word => scene.page.em("heavy", word.text)),
                        scene.width * scene.page.fill, scene.height * scene.page.fill * 0.47,
                        { gap: 0.27, lead: 1.04, center: true, rtl: Folio.isRtl(words), maxSize: scene.height * 0.26 * scene.page.textScale })

                    Repeater {
                        model: sheet.words

                        FolioText {
                            id: word
                            required property var modelData
                            required property int index
                            readonly property var spot: sheet.layout.words[index] ?? scene.nowhere
                            readonly property bool lit: index < sheet.sung
                            // 1 as it is struck, ringing out to 0.
                            property real hit: 0
                            onLitChanged: if (lit && sheet.current && Appearance.animationsEnabled) strike.restart()
                            SpringAnimation { id: strike; target: word; property: "hit"; from: 1; to: 0; spring: 6; damping: 0.24; epsilon: 0.005 }
                            page: scene.page
                            face: "heavy"
                            size: spot.size
                            text: scene.page.shape("heavy", modelData.text)
                            x: (sheet.width - sheet.layout.width) / 2 + spot.x
                            y: (sheet.height - sheet.layout.height) / 2 + spot.y - hit * spot.size * 0.07
                            height: spot.h
                            scale: 1 + 0.13 * hit
                            tone: Math.abs(face.off) < 0.5 ? scene.paper : scene.ink
                            opacity: !sheet.current && lit ? 0.5 : lit ? 1 : 0.5
                            Behavior on opacity { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 90 } }
                        }
                    }
                }
            }
        }
    }
}
