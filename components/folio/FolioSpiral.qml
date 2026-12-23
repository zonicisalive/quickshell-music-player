pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Spiral: the lines wind round a column that turns to bring each word to the
// front. The far side shows through, back to front.
FolioScene {
    id: scene
    readonly property real most: Math.min(height * 0.27, width * 0.17) * page.textScale
    readonly property real radius: Math.max(width * 0.42, most * 3)
    // How far down one time round goes.
    readonly property real drop: most * 1.5
    property var lines: []
    property real end: 0
    property var angles: []

    readonly property int current: Math.max(0, Math.min(words.length, sung) - 1)
    property real turn: angles[current] ?? 0
    Behavior on turn { enabled: Appearance.animationsEnabled && scene.lines.length > 0; SpringAnimation { spring: 1.8; damping: 0.24; epsilon: 0.02 } }
    property real entry: Appearance.animationsEnabled ? 1 : 0
    NumberAnimation on entry { running: Appearance.animationsEnabled; from: 1; to: 0; duration: 900; easing.type: Easing.OutQuint }

    leaveDuration: 420
    opacity: (1 - leaveT) * (1 - entry * entry)

    Component.onCompleted: scene.add(scene.lineIndex, scene.words)

    function accepts(index: int): bool {
        return !scene.leaving && scene.page.sceneFor(index).section === scene.page.sceneFor(scene.lineIndex).section;
    }
    function add(index: int, words: var): void {
        const first = scene.lines.length === 0;
        const ems = words.map(word => scene.page.room("heavy", word));
        const size = Math.min(scene.most, scene.radius * 1.5 / Math.max(1, ...ems));
        const way = Folio.isRtl(words) ? -1 : 1;
        const degrees = length => 2 * Math.atan(length / 2 / scene.radius) * 180 / Math.PI;
        const angles = [], depths = [];
        // Down the column always; round it whichever way the line is read.
        let at = first ? 0 : scene.end + degrees(size * 1.2);
        for (let i = 0; i < ems.length; i++) {
            const half = degrees(ems[i] * size) / 2;
            at += first && i === 0 ? 0 : half;
            angles.push(at);
            at += half + degrees(size * 0.35);
        }
        scene.end = at;
        for (const line of scene.lines)
            line.over = true;
        for (const line of scene.lines.slice(0, -1))
            line.destroy();
        scene.lines = scene.lines.slice(-1).concat([lineComponent.createObject(column, { words: words, angles: angles, size: size, way: way })]);
        scene.words = words;
        scene.way = way;
        scene.angles = angles;
    }
    property int way: 1

    FolioSpace {
        id: room
        distance: Math.max(scene.width, scene.height) * 1.0
        aimZ: scene.radius
        aimY: scene.turn / 360 * scene.drop
        roll: -7
        pitch: -10 + 5 * Math.sin(scene.page.clock * 0.4) * Math.min(1.4, scene.page.moveStrength)
        zoom: (1 + 0.03 * scene.page.pulse) * (1 - 0.35 * scene.entry) * (1 + 0.5 * scene.leaveT)
        Item { id: column }
    }

    Component {
        id: lineComponent
        Item {
            id: line
            required property var words
            required property var angles
            required property real size
            required property int way
            property bool over: false
            readonly property int sung: over ? words.length : scene.sung

            Repeater {
                model: line.words
                FolioPlane {
                    space: room
                    id: word
                    required property var modelData
                    required property int index
                    readonly property real angle: line.angles[index] ?? 0
                    readonly property real off: angle - scene.turn
                    readonly property bool now: !line.over && index === scene.current && line.sung > 0
                    readonly property int way: line?.way ?? 1
                    // Words can outlive the scene by a moment while it is taken down.
                    readonly property real turned: !scene ? 0 : way * off + 6 * Math.sin(scene.page.clock * 0.5) * Math.min(1.4, scene.page.moveStrength)
                        + (scene.entry * 140 - scene.leaveT * 120) * way
                    // 1 at the front, -1 at the back.
                    readonly property real front: Math.cos(turned * Math.PI / 180)
                    width: label.implicitWidth
                    height: line.size * 1.1
                    place: Folio.chain([Folio.moved(0, angle / 360 * (scene?.drop ?? 0), 0), Folio.turnedY(turned), Folio.moved(0, 0, scene?.radius ?? 0)])
                    visible: Math.abs(off) < 500 && opacity > 0.01
                    // Round the back its words would be the wrong way round, right behind these.
                    opacity: Math.max(0, Math.min(1, front * 5)) * Math.max(0, 1 - Math.abs(off) / 500)

                    FolioText {
                        id: label
                        spread: 0.5
                        page: scene.page
                        face: "heavy"
                        size: line.size
                        text: scene.page.shape("heavy", word.modelData.text)
                        height: word.height
                        sungWord: word.modelData
                        tone: scene.ink
                        opacity: word.now ? 1 : word.index < line.sung ? 0.5 : 0.22
                        Behavior on opacity { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 200 } }
                    }
                }
            }
        }
    }
}
