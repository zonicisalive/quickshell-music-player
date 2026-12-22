pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Horizon: a ruled floor running off into the distance. Each word stands up off
// it as it is sung; when a row is done it falls flat and the view moves on over
// it to the next.
FolioScene {
    id: scene
    readonly property real most: Math.min(height * 0.34, width * 0.24) * page.textScale
    readonly property real gap: most * 1.4
    property var rows: []
    property int counter: 0
    readonly property int front: {
        let found = 0;
        for (const row of scene.rows) {
            if (row.reached)
                found = row.number;
        }
        return found;
    }

    leaveDuration: 380
    opacity: 1 - leaveT

    Component.onCompleted: scene.set(scene.words)

    function accepts(index: int): bool {
        return !scene.leaving && scene.page.sceneFor(index).section === scene.page.sceneFor(scene.lineIndex).section;
    }
    function add(index: int, words: var): void {
        for (const row of scene.rows)
            row.over = true;
        for (const row of scene.rows.slice(0, -3))
            row.destroy();
        scene.rows = scene.rows.slice(-3);
        scene.words = words;
        scene.set(words);
    }
    function set(words: var): void {
        const ems = words.map(word => scene.page.room("heavy", word));
        const list = scene.rows.slice();
        const rtl = Folio.isRtl(words);
        for (const piece of Folio.pieces(ems, 5.6, 0.28)) {
            const size = Math.min(scene.most, scene.width * scene.page.fill / Math.max(0.5, piece.width));
            // Middle of each word along the row.
            const spots = [];
            let x = -piece.width * size / 2;
            for (let i = piece.first; i <= piece.last; i++) {
                const w = ems[i] * size;
                spots.push({ x: (rtl ? -1 : 1) * (x + w / 2), w: w });
                x += w + 0.28 * size;
            }
            list.push(rowComponent.createObject(floor, {
                words: words.slice(piece.first, piece.last + 1), first: piece.first, size: size,
                spots: spots, number: scene.counter++
            }));
        }
        scene.rows = list;
    }

    FolioSpace {
        id: room
        distance: Math.max(scene.width, scene.height) * 0.8
        middleY: scene.height * 0.47
        aimY: -scene.most * 0.42
        aimZ: -scene.front * scene.gap
        Behavior on aimZ { enabled: Appearance.animationsEnabled && scene.rows.length > 0; SpringAnimation { spring: 1.4; damping: 0.24; epsilon: 0.05 } }
        yaw: 13 * Math.sin(scene.page.clock * 0.42 + scene.lineIndex * 2) * Math.min(1.4, scene.page.moveStrength)
        pitch: -17 - 3 * Math.sin(scene.page.clock * 0.31) * Math.min(1.4, scene.page.moveStrength) - 30 * scene.leaveT
        zoom: 1 + 0.02 * scene.page.pulse

        // The rules, all on one sheet. It keeps up with the view a rule at a
        // time, so they seem to stay where they are.
        FolioPlane {
            id: grid
            space: room
            readonly property real pitchOf: scene.gap / 2
            readonly property int back: 12
            readonly property int fore: 3
            width: scene.gap * 13
            height: pitchOf * (back + fore)
            pivotY: 1
            place: Folio.chain([Folio.moved(0, 0, (Math.floor(room.aimZ / pitchOf) + fore) * pitchOf), Folio.turnedX(90)])

            Repeater {
                model: grid.back + grid.fore
                Rectangle {
                    required property int index
                    y: grid.height - index * grid.pitchOf - 2
                    width: grid.width
                    height: 2
                    color: scene.ink
                    antialiasing: true
                    opacity: 0.3 * Math.min(1, Math.max(0, 1 - (index - grid.fore) / grid.back))
                }
            }
            Repeater {
                model: 21
                Rectangle {
                    required property int index
                    x: grid.width / 20 * index - 1
                    width: 2
                    height: grid.height
                    antialiasing: true
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.alpha(scene.ink, 0) }
                        GradientStop { position: 0.8; color: Qt.alpha(scene.ink, 0.3) }
                    }
                }
            }
        }
        Item { id: floor }
    }

    Component {
        id: rowComponent
        Item {
            id: row
            required property var words
            required property int first
            required property real size
            required property var spots
            required property int number
            property bool over: false
            readonly property int sung: over ? words.length : Math.max(0, Math.min(words.length, scene.sung - first))
            readonly property bool reached: over || sung > 0
            property real down: number < scene.front ? 1 : 0
            Behavior on down { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 620; easing.type: Easing.OutBounce; easing.amplitude: 0.5 } }

            Repeater {
                model: row.words
                FolioPlane {
                    space: room
                    id: word
                    required property var modelData
                    required property int index
                    readonly property var spot: row.spots[index]
                    property real t: index < row.sung ? 1 : 0
                    Behavior on t { enabled: Appearance.animationsEnabled; SpringAnimation { spring: 2.6; damping: 0.2; epsilon: 0.002 } }
                    width: spot.w
                    height: row.size * 0.92
                    pivotY: 1
                    place: Folio.chain([Folio.moved(spot.x, 0, -(row?.number ?? 0) * (scene?.gap ?? 0)), Folio.turnedX(84 * (1 - t) + 89 * (row?.down ?? 0))])
                    visible: t > 0.02 && row && scene ? scene.front - row.number < 3 : false
                    opacity: !row || !scene ? 0 : Math.min(1, t * 2) * (1 - 0.5 * row.down) * Math.max(0, 1 - Math.max(0, scene.front - row.number - 1) * 0.8)
                    Behavior on opacity { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 200 } }
                    FolioText {
                        page: scene.page
                        face: "heavy"
                        size: row.size
                        text: scene.page.shape("heavy", word.modelData.text)
                        anchors.centerIn: parent
                        spread: 0.5
                        sungWord: word.modelData
                        tone: scene.ink
                    }
                }
            }
        }
    }
}
