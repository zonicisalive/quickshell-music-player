pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Block: a solid bar floating over the page with a line on each long side. It
// rolls a quarter turn to bring up the next one.
FolioScene {
    id: scene
    readonly property real w: width * Math.min(0.84, 0.8 * page.textScale)
    readonly property real h: Math.min(height * 0.6, w * 0.62)
    readonly property int way: Folio.noise(lineIndex, 21) < 0.5 ? 1 : -1
    property int quarters: 0
    // The side the second line comes up on is the one in colour.
    readonly property int brightSide: way > 0 ? 3 : 1
    readonly property color bright: page.accentFor(ink)
    property var lines: []

    property real roll: 0
    // Over and still: anything that swings after it is in the way of reading.
    Behavior on roll { enabled: Appearance.animationsEnabled; NumberAnimation { duration: scene.quick > 0.5 ? 420 : 620; easing.type: Easing.InOutCubic } }
    // On edge it is wider than it is lying flat; held back so that it doesn't come at the viewer.
    readonly property real edge: Math.abs(Math.sin(2 * roll * Math.PI / 180))
    // Swings in from the side.
    property real entry: 1
    Behavior on entry { enabled: Appearance.animationsEnabled; SpringAnimation { spring: 1.4; damping: 0.32; epsilon: 0.001 } }

    leaveDuration: 420
    opacity: 1 - leaveT * leaveT

    Component.onCompleted: {
        scene.lines = [lineComponent.createObject(box, { words: scene.words, base: 0 })];
        scene.entry = 0;
    }

    function departure(): var {
        return { x: (width - w) / 2, y: (height - h) / 2, w: w, h: h, angle: 0, radius: 0, ink: 1, alpha: 1 };
    }
    function accepts(index: int): bool {
        return !scene.leaving && scene.page.sceneFor(index).section === scene.page.sceneFor(scene.lineIndex).section;
    }
    function add(index: int, words: var): void {
        for (const line of scene.lines)
            line.over = true;
        // The side it leaves by is long out of view by the time it is needed.
        for (const line of scene.lines.slice(0, -1))
            line.destroy();
        scene.quarters += scene.way;
        scene.lines = scene.lines.slice(-1).concat([lineComponent.createObject(box, { words: words, base: -90 * scene.quarters })]);
        scene.words = words;
        scene.roll = 90 * scene.quarters;
    }

    FolioSpace {
        id: room
        yaw: 7 * Math.sin(scene.page.clock * 0.5 + scene.lineIndex) * Math.min(1.4, scene.page.moveStrength)
            + 75 * scene.entry * scene.way + scene.leaveT * 70 * scene.way
        pitch: 4 * Math.sin(scene.page.clock * 0.37 + 1) * Math.min(1.4, scene.page.moveStrength) - 25 * scene.entry
        zoom: (1 - 0.5 * scene.entry) * (1 - 0.6 * scene.leaveT) * (1 + 0.015 * scene.page.pulse) * (1 - 0.2 * scene.edge)
        aimZ: scene.h / 2

        // The bar: four long sides and two ends, each a little lighter the
        // more it turns away.
        Repeater {
            model: 6
            FolioPlane {
                space: room
                id: side
                required property int index
                readonly property bool end: index > 3
                width: end ? scene.h : scene.w
                height: scene.h
                place: end
                    ? Folio.chain([Folio.turnedX(scene.roll), Folio.turnedY(index === 4 ? 90 : -90), Folio.moved(0, 0, scene.w / 2)])
                    : Folio.chain([Folio.turnedX(scene.roll + index * 90), Folio.moved(0, 0, scene.h / 2)])
                readonly property var turned: Folio.chain([room.stance, place])
                visible: room.faces(place)
                Rectangle {
                    anchors.fill: parent
                    antialiasing: true
                    color: ColorUtils.mix(side.index === scene.brightSide ? scene.bright : scene.ink, scene.paper,
                        1 - 0.55 * Math.pow(1 - Math.max(0, Math.min(1, side.turned[10] / Math.max(0.01, room.zoom))), 0.8))
                }
            }
        }
        Item { id: box }
    }

    Component {
        id: lineComponent
        FolioPlane {
            space: room
            id: line
            required property var words
            required property real base
            property bool over: false
            readonly property bool onBright: ((Math.round(-base / 90) * -1) % 4 + 4) % 4 === scene.brightSide
            readonly property int sung: over ? words.length : scene.sung
            readonly property var layout: Folio.fit(words.map(word => scene.page.room("heavy", word)),
                scene.w * 0.88, scene.h * 0.82,
                { gap: 0.26, lead: 1.06, rtl: Folio.isRtl(words), maxSize: scene.h * 0.5 })
            width: layout.width
            height: layout.height
            place: Folio.chain([Folio.turnedX(scene.roll + base), Folio.moved(0, 0, scene.h / 2 + 0.5)])
            visible: room.faces(place)

            Repeater {
                model: line.words
                FolioText {
                    id: word
                    required property var modelData
                    required property int index
                    readonly property var spot: line.layout.words[index] ?? scene.nowhere
                    property real t: index < line.sung ? 1 : 0
                    Behavior on t { enabled: Appearance.animationsEnabled; SpringAnimation { spring: 3; damping: 0.22; epsilon: 0.005 } }
                    page: scene.page
                    face: "heavy"
                    size: spot.size
                    text: scene.page.shape("heavy", modelData.text)
                    x: spot.x
                    y: spot.y
                    height: spot.h
                    // Its own word can't be in the colour of the side it is on.
                    sungWord: line.onBright && modelData.key ? Object.assign({}, modelData, { key: false }) : modelData
                    tone: scene.paper
                    opacity: !scene ? 0 : Math.max(scene.faint(0.16), Math.min(1, scene.faint(0.16) + (1 - scene.faint(0.16)) * t))
                    scale: 0.9 + 0.1 * t
                }
            }
        }
    }
}
