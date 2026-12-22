pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "../../common"
import "folio.js" as Folio

// Dial: lines are set one after another around the rim of a large wheel, which
// turns to bring each word upright as it is sung. The next line follows the
// last one round, so two lines are never in the same place.
FolioScene {
    id: scene
    // The wheel is cut for its first line; later ones may only be set smaller.
    readonly property real most: height * 0.3 * page.textScale
    property real size: most
    readonly property real radius: Math.max(width * 0.62, height * 0.95)
    // Angle of each word's middle around the rim, for the line being sung.
    property var angles: []
    // Where the last line set ends, in degrees, and which way it ran.
    property real end: 0
    property int way: 0

    Component.onCompleted: scene.add(scene.lineIndex, scene.words)

    function accepts(index: int): bool {
        return !scene.leaving && scene.page.sceneFor(index).section === scene.page.sceneFor(scene.lineIndex).section;
    }

    function add(index: int, words: var): void {
        const ems = words.map(word => scene.page.room("heavy", word));
        const first = scene.way === 0;
        const fit = Math.min(scene.size, scene.width * scene.page.fill * 0.82 / Math.max(1, ...ems));
        const way = Folio.isRtl(words) ? -1 : 1;
        const degrees = length => length / scene.radius * 180 / Math.PI;
        if (first)
            scene.size = fit;
        let at = first ? 0 : Math.abs(scene.end) + degrees(fit * 1.1);
        // The wheel can't run on both ways: a line of the other direction
        // starts half a turn off, out of sight.
        if (!first && way !== scene.way)
            at = 180;
        const angles = [];
        for (let i = 0; i < ems.length; i++) {
            const half = degrees(ems[i] * fit / 2);
            at += first && i === 0 ? 0 : half;
            angles.push(way * at);
            at += half + degrees(fit * 0.45);
        }
        scene.end = way * at;
        scene.way = way;
        for (const line of hub.lines)
            line.over = true;
        // Two lines ago is well out of sight.
        for (const line of hub.lines.slice(0, -1))
            line.destroy();
        hub.lines = hub.lines.slice(-1).concat([lineComponent.createObject(hub, { words: words, angles: angles, size: fit })]);
        scene.words = words;
        scene.angles = angles;
    }

    readonly property int current: Math.max(0, Math.min(words.length, sung) - 1)
    property real turn: -(angles[current] ?? 0)
    Behavior on turn { enabled: Appearance.animationsEnabled && hub.lines.length > 0; SpringAnimation { spring: 2.4; damping: 0.26; epsilon: 0.02 } }

    leaveDuration: 380

    function rim(): var {
        const r = radius - size * 0.86;
        return { x: width / 2 - r, y: hub.y - r, w: 2 * r, h: 2 * r, angle: 0, radius: 1, ink: 1.5 / r, alpha: 0.9 };
    }
    function arrival(): var { return rim(); }
    function departure(): var { return rim(); }
    opacity: 1 - leaveT

    // Rolls in from the right and on out to the left.
    property real entry: Appearance.animationsEnabled ? 1 : 0
    NumberAnimation on entry { running: Appearance.animationsEnabled; from: 1; to: 0; duration: 620; easing.type: Easing.OutQuint }

    Item {
        id: hub
        property var lines: []
        x: scene.width / 2
        y: scene.height * 0.4 + scene.radius
        rotation: scene.turn + scene.entry * 24 - scene.leaveT * 24
    }

    Component {
        id: lineComponent

        Item {
            id: line
            required property var words
            required property var angles
            required property real size
            // Another line has taken its place at the top.
            property bool over: false
            readonly property int sung: over ? words.length : scene.sung

            Repeater {
                model: line.words

                Item {
                    id: word
                    required property var modelData
                    required property int index
                    readonly property real angle: line.angles[index] ?? 0
                    readonly property bool now: !line.over && index === scene.current && line.sung > 0
                    rotation: angle
                    // A long line reaches right round the wheel; only this side
                    // of it is there. The last line goes as it passes the top.
                    visible: Math.abs(angle + scene.turn) < 100

                    FolioText {
                        id: label
                        page: scene.page
                        face: "heavy"
                        size: line.size
                        text: scene.page.shape("heavy", word.modelData.text)
                        height: line.size * 1.2
                        x: -width / 2
                        y: -scene.radius - height / 2
                        spread: 0.5
                        transform: [label.acting, sway]
                        FolioSway {
                            id: sway
                            page: scene.page; seed: word.index; size: line.size
                            w: label.width; h: label.height; landed: word.index < line.sung; rise: 0.5
                        }
                        sungWord: word.modelData
                        tone: scene.ink
                        opacity: word.now ? 1 : word.index < line.sung ? 0.4 : 0.2
                        Behavior on opacity { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 200 } }
                    }
                }
            }
        }
    }

    // Rim: a rule, and ticks that turn with the wheel at their own rate.
    Repeater {
        model: [
            { inset: 0.86, width: 1.5, dash: null, rate: 0, alpha: 0.9 },
            { inset: 1.12, width: 9, dash: [0.16, 1.5], rate: 1, alpha: 0.6 },
            { inset: 1.42, width: 1, dash: [6, 6], rate: -0.5, alpha: 0.6 }
        ]

        Shape {
            id: rim
            required property var modelData
            readonly property real r: scene.radius - scene.size * modelData.inset
            x: hub.x
            y: hub.y
            transformOrigin: Item.TopLeft
            rotation: hub.rotation * modelData.rate
            // The solid rule is the shape that carries over.
            opacity: scene.awaiting && !modelData.dash ? 0 : modelData.alpha
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: scene.ink
                strokeWidth: rim.modelData.width
                strokeStyle: rim.modelData.dash ? ShapePath.DashLine : ShapePath.SolidLine
                dashPattern: rim.modelData.dash ?? [1, 0]
                capStyle: ShapePath.FlatCap
                fillColor: "transparent"
                PathAngleArc { centerX: 0; centerY: 0; radiusX: rim.r; radiusY: rim.r; startAngle: 0; sweepAngle: 360 }
            }
        }
    }
}
