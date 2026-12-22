pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "../../services"
import "folio.js" as Folio

// Score: the song is written along a wall that runs off into the distance and
// slides past an upright bar as it is sung. Over every word is a ring the size
// of how long it is held.
FolioScene {
    id: scene
    readonly property real most: Math.min(height * 0.36, width * 0.27) * page.textScale
    readonly property real gap: 0.56
    property var lines: []
    property real end: 0
    property int way: 1
    property int current: lineIndex
    leaveDuration: 420
    opacity: 1 - leaveT

    Component.onCompleted: scene.add(scene.lineIndex, scene.words)

    function accepts(index: int): bool {
        return !scene.leaving && scene.page.sceneFor(index).section === scene.page.sceneFor(scene.lineIndex).section;
    }
    // Middles and widths of the words of the line being sung.
    property var spots: []
    property real size: most
    function add(index: int, words: var): void {
        const ems = words.map(word => scene.page.room("heavy", word));
        const size = scene.most;
        const spots = [];
        let x = scene.lines.length > 0 ? scene.end + size * 1.2 : 0;
        for (const em of ems) {
            // A long word is set smaller, to be read whole.
            const own = Math.min(size, scene.width * 0.66 / Math.max(0.5, em));
            spots.push({ at: x + em * own / 2, w: em * own, size: own });
            x += em * own + scene.gap * size;
        }
        scene.end = x - scene.gap * size;
        scene.way = Folio.isRtl(words) ? -1 : 1;
        for (const line of scene.lines)
            line.over = true;
        for (const line of scene.lines.slice(0, -1))
            line.destroy();
        scene.lines = scene.lines.slice(-1).concat([lineComponent.createObject(wall, { words: words, spots: spots, size: size })]);
        scene.current = index;
        scene.words = words;
        scene.size = size;
        scene.spots = spots;
    }
    readonly property var here: spots[Math.max(0, Math.min(words.length, sung) - 1)] ?? null

    component Slide: Behavior {
        enabled: Appearance.animationsEnabled && scene.lines.length > 0
        SpringAnimation { spring: 2; damping: 0.27; epsilon: 0.05 }
    }
    property real along: here?.at ?? 0
    Slide on along {}
    property real mark: here ? here.at + here.w / 2 + scene.size * scene.gap / 2 : 0
    Slide on mark {}
    property real entry: Appearance.animationsEnabled ? 1 : 0
    NumberAnimation on entry { running: Appearance.animationsEnabled; from: 1; to: 0; duration: 800; easing.type: Easing.OutQuint }

    FolioSpace {
        id: room
        readonly property real sway: Math.min(1.4, scene.page.moveStrength)
        distance: Math.max(scene.width, scene.height) * 0.8
        middleX: scene.width * (0.5 - 0.12 * scene.way)
        middleY: scene.height * 0.5
        aimX: scene.way * (scene.along - scene.width * 0.8 * scene.entry + scene.width * 1.2 * scene.leaveT * scene.leaveT)
        aimY: -scene.size * 0.12
        yaw: scene.way * (43 + 5 * Math.sin(scene.page.clock * 0.37) * sway + 30 * scene.entry)
        pitch: 4 * Math.sin(scene.page.clock * 0.29 + 1) * sway
        roll: -scene.way * 9
        zoom: 1 + 0.03 * scene.page.pulse

        // The strip under the words, with where we are in the song.
        FolioPlane {
            id: strip
            space: room
            width: scene.size * 9
            height: scene.size * 0.62
            place: Folio.moved(scene.way * (scene.mark + scene.size * 4.72), scene.size * 1.02, 0)
            Rectangle {
                anchors.fill: parent
                antialiasing: true
                color: scene.ink
            }
            FolioText {
                page: scene.page
                face: "heavy"
                size: scene.size * 0.46
                text: scene.page.shape("heavy", scene.page.wordless ? scene.page.songArtist
                    : scene.page.plan[scene.current]?.dark ? Translation.tr("Chorus") : Translation.tr("Verse"))
                x: scene.way > 0 ? scene.size * 0.3 : parent.width - width - scene.size * 0.3
                height: parent.height
                tone: scene.paper
            }
        }
        // Lines that run off with it.
        Repeater {
            model: [-2.5, -1.75, 2.1]
            FolioPlane {
                required property real modelData
                space: room
                width: scene.size * 12
                height: 1.2
                place: Folio.moved(scene.way * (scene.along + scene.size * 4.6), scene.size * modelData, 0)
                Rectangle { anchors.fill: parent; antialiasing: true; color: scene.ink; opacity: 0.32 }
            }
        }
        // Where the singing is.
        FolioPlane {
            space: room
            width: scene.size * 0.15
            height: scene.height * 2.4
            place: Folio.moved(scene.way * scene.mark, 0, 0)
            Rectangle { anchors.fill: parent; antialiasing: true; color: scene.ink }
        }

        Item { id: wall }
    }

    Component {
        id: lineComponent
        Item {
            id: line
            required property var words
            required property var spots
            required property real size
            property bool over: false
            readonly property int sung: over ? words.length : scene?.sung ?? 0

            Repeater {
                model: line.words

                FolioPlane {
                    id: word
                    required property var modelData
                    required property int index
                    readonly property var spot: line.spots[index]
                    readonly property bool lit: index < line.sung
                    readonly property bool now: !line.over && index === line.sung - 1
                    readonly property real size: line.size
                    readonly property real close: !scene ? 1 : room.nearness(scene.way * spot.at, 0, 0)
                    space: room
                    width: spot.w
                    height: size * 3
                    place: Folio.moved((scene?.way ?? 1) * spot.at, 0, 0)
                    visible: close < 0.55 && close > -8
                    opacity: Math.max(0, Math.min(1, (0.55 - close) / 0.2))

                    property real t: lit ? 1 : 0
                    Behavior on t { enabled: Appearance.animationsEnabled; SpringAnimation { spring: 2.6; damping: 0.2; epsilon: 0.004 } }

                    // The rule, and the word's own ring on it.
                    Rectangle {
                        x: -word.size * (scene?.gap ?? 0) / 2
                        y: word.size * 0.42
                        width: word.width + word.size * (scene?.gap ?? 0)
                        height: 1
                        antialiasing: true
                        color: scene?.ink ?? "black"
                        opacity: 0.55
                    }
                    Rectangle {
                        id: ring
                        width: word.size * (0.12 + 0.44 * Math.min(1, word.modelData.d / 1.4))
                        height: width
                        radius: width / 2
                        x: (word.width - width) / 2
                        y: word.size * 0.42 - height / 2
                        antialiasing: true
                        color: Qt.alpha(scene?.ink ?? "black", Math.max(0, Math.min(1, word.t)))
                        border.width: 1.2
                        border.color: scene?.ink ?? "black"
                        opacity: 0.8
                        scale: 1 + 0.35 * Math.sin(Math.PI * Math.max(0, Math.min(1, word.t)))
                    }
                    Rectangle {
                        x: word.width / 2
                        y: ring.y + ring.height
                        width: 1
                        height: Math.max(0, word.size * 0.98 - y)
                        antialiasing: true
                        color: scene?.ink ?? "black"
                        opacity: 0.4
                    }
                    FolioText {
                        page: scene.page
                        face: "heavy"
                        size: word.spot.size
                        text: scene.page.shape("heavy", word.modelData.text)
                        y: word.size * 0.9
                        height: word.size * 1.2
                        sungWord: word.modelData
                        tone: scene.ink
                        opacity: word.now ? 1 : word.lit ? 0.5 : 0.34
                        Behavior on opacity { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 160 } }
                    }
                }
            }
        }
    }
}
