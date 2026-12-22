pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Facets: the words to come lie broken over hills of folded paper. Each is
// drawn up out of them as it is sung and comes together in the verse above.
FolioScene {
    id: scene
    readonly property real cell: Math.max(26, Math.min(width, height) * 0.13)
    readonly property real slant: (lineIndex % 3 === 1 ? 1 : -1) * (3 + 3 * Folio.noise(lineIndex, 31))
    layout: {
        const boxW = width * page.fill * 0.98, boxH = height * page.fill * 0.62;
        const set = Folio.fit(words.map(word => page.room("heavy", word)), boxW, boxH, {
            gap: 0.24, lead: 1.03, weights: Folio.emphasis(words), rtl: Folio.isRtl(words), maxSize: height * 0.27 * page.textScale });
        // Rows start where they like, as far as there is room.
        const ends = [], starts = [];
        for (const word of set.words) {
            ends[word.row] = Math.max(ends[word.row] ?? 0, word.x + word.w);
            starts[word.row] = Math.min(starts[word.row] ?? 1e9, word.x);
        }
        const free = ends.map((end, r) => (set.width - end + starts[r]) * Folio.noise(lineIndex * 7 + r, 32) - starts[r]);
        return Object.assign({}, set, { words: set.words.map(word => Object.assign({}, word, { x: word.x + free[word.row] })) });
    }
    readonly property real fitted: Folio.tiltScale(layout.width, layout.height, slant, width * 0.94, height * 0.68)
    readonly property real across: (width - layout.width) / 2
    readonly property real up: height * 0.37 - layout.height / 2
    leaveDuration: 460
    function gaze(): var {
        const spot = layout.words[Math.max(0, sung - 1)] ?? nowhere;
        return { x: across + spot.x + spot.w / 2, y: up + spot.y + spot.h / 2 };
    }

    property real open: Appearance.animationsEnabled ? 0 : 1
    NumberAnimation on open { running: Appearance.animationsEnabled; from: 0; to: 1; duration: 640; easing.type: Easing.OutQuint }

    ShaderEffect {
        // Past the edges, so the camera never shows where it ends.
        readonly property real spare: scene.slot?.sliding ? 0 : scene.width * 0.08
        x: -spare
        y: scene.height * 0.45
        width: scene.width + 2 * spare
        height: scene.page.height - scene.page.stageTop - y + spare
        opacity: Math.min(1, scene.open * 1.6) * (1 - scene.leaveT)
        fragmentShader: "terrain.qsb"
        property size size: Qt.size(width, height)
        property point origin: Qt.point(x, y + scene.height * 0.3 * (scene.open - 1))
        property real cell: scene.cell
        property real ridge: scene.height * 0.74 - scene.cell * 0.35 * scene.page.pulse
        property real light: scene.page.clock * 0.5 + scene.lineIndex
        property real depth: scene.dark ? 1.25 : 1
    }

    Item {
        anchors.fill: parent
        transform: Rotation { origin.x: scene.width / 2; origin.y: scene.height * 0.37; angle: scene.slant + 1.2 * Math.sin(scene.page.clock * 0.4) }

        Repeater {
            model: scene.words

            Item {
                id: word
                required property var modelData
                required property int index
                readonly property var spot: scene.layout.words[index] ?? scene.nowhere
                readonly property int ahead: index - scene.sung
                readonly property bool lit: ahead < 0
                property real t: lit ? 1 : 0
                Behavior on t { enabled: Appearance.animationsEnabled; SpringAnimation { spring: 2.4; damping: 0.27; epsilon: 0.001 } }

                // Where it lies until then: the next in front, one more to come.
                readonly property real lying: Math.min(scene.height * 0.2, scene.width * 0.36 / Math.max(0.4, spot.w / spot.size)) / spot.size
                property real lane: Math.max(0, Math.min(2, ahead))
                Behavior on lane { enabled: Appearance.animationsEnabled; SpringAnimation { spring: 2; damping: 0.3; epsilon: 0.002 } }
                readonly property real waitX: scene.width * (0.3 + 0.44 * lane)
                readonly property real waitY: scene.height * 0.87
                readonly property real homeX: scene.width / 2 + (scene.across + spot.x + spot.w / 2 - scene.width / 2) * scene.fitted
                readonly property real homeY: scene.height * 0.37 + (scene.up + spot.y + spot.h / 2 - scene.height * 0.37) * scene.fitted
                readonly property real size: lying + (scene.fitted - lying) * t
                readonly property real broken: Math.max(0, Math.min(1, 1 - t)) * 0.62 + scene.leaveT
                readonly property real pad: spot.size * 0.35

                width: spot.w + 2 * pad
                height: spot.h + 2 * pad
                x: waitX + (homeX - waitX) * t - width / 2
                y: waitY + (homeY - waitY) * t - height / 2 + scene.leaveT * scene.leaveT * scene.height * 0.12
                scale: size
                visible: opacity > 0.01
                opacity: (lit ? 1 : Math.max(0, 1 - Math.abs(lane - 0.4) * 0.62) * 0.75 * scene.open) * (1 - scene.leaveT * scene.leaveT)
                Behavior on opacity { enabled: Appearance.animationsEnabled && !scene.leaving; NumberAnimation { duration: 160 } }

                layer.enabled: broken > 0.004
                layer.effect: ShaderEffect {
                    fragmentShader: "facets.qsb"
                    property size size: Qt.size(word.width * word.size, word.height * word.size)
                    property point origin: Qt.point(word.x + word.width * (1 - word.size) / 2, word.y + word.height * (1 - word.size) / 2)
                    property real cell: scene.cell
                    property real broken: word.broken
                    property real ghost: word.lit && !scene?.leaving ? 4 * word.t * (1 - Math.min(1, word.t)) * word.spot.size * 0.16 : 0
                }

                FolioText {
                    id: label
                    page: scene.page
                    face: "heavy"
                    size: word.spot.size
                    text: scene.page.shape("heavy", word.modelData.text)
                    x: word.pad
                    y: word.pad
                    height: word.spot.h
                    sungWord: word.modelData
                    tone: scene.ink
                    transform: [label.acting, sway]
                    FolioSway {
                        id: sway
                        page: scene.page; seed: word.index; size: word.spot.size
                        w: label.width; h: label.height; landed: word.lit; rise: 0
                    }
                }
            }
        }
    }
}
