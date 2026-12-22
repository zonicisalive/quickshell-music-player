pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Steps: the line climbs or descends a staircase drawn a tread at a time, and
// the view walks along with it.
FolioScene {
    id: scene
    readonly property var ems: words.map(word => page.room("heavy", word))
    readonly property real size: Math.min(height * 0.21 * page.textScale, width * page.fill * 0.62 / Math.max(1, ...ems))
    readonly property int way: Folio.isRtl(words) ? -1 : 1
    readonly property int climb: Folio.noise(lineIndex, 6) < 0.6 ? -1 : 1
    readonly property real rise: size * 1.2
    // Where each tread starts, and how long it is.
    readonly property var treads: {
        const out = [];
        let at = 0;
        for (const em of ems) {
            const w = (em + 0.36) * size;
            out.push({ x: at, w: w });
            at += w;
        }
        return out;
    }
    readonly property int current: Math.max(0, sung - 1)
    readonly property var tread: treads[current] ?? ({ x: 0, w: 0 })

    property real viewX: way * (tread.x + tread.w / 2)
    property real viewY: climb * current * rise
    Behavior on viewX { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 480; easing.type: Easing.OutQuint } }
    Behavior on viewY { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 480; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }

    leaveDuration: 380

    function treadAt(index: int): var {
        const own = treads[index];
        return own ? { x: width / 2 - own.w / 2, y: height * 0.52 + size * 0.52, w: own.w, h: Math.max(1.5, size * 0.045),
                       angle: 0, radius: 0, ink: 1, alpha: 1 } : null;
    }
    function arrival(): var { return treadAt(0); }
    function departure(): var { return treadAt(current); }
    opacity: 1 - leaveT

    Item {
        // Runs on up (or down) the stairs as it goes.
        x: scene.width / 2 - scene.viewX - scene.way * scene.leaveT * scene.width * 0.4
        y: scene.height * 0.52 - scene.viewY - scene.climb * scene.leaveT * scene.height * 0.4

        Repeater {
            model: scene.words

            Item {
                id: step
                required property var modelData
                required property int index
                readonly property var own: scene.treads[index] ?? ({ x: 0, w: 0 })
                readonly property bool shown: index < scene.sung
                property real t: shown ? 1 : 0
                Behavior on t { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
                // Words already passed sit back.
                property real weight: index < scene.current ? 0.45 : 1
                Behavior on weight { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 260 } }
                x: scene.way > 0 ? own.x : -own.x - own.w
                y: scene.climb * index * scene.rise
                width: own.w

                FolioText {
                    id: label
                    page: scene.page
                    face: "heavy"
                    size: scene.size
                    text: scene.page.shape("heavy", step.modelData.text)
                    height: scene.size * 1.1
                    transform: [label.acting, sway]
                    FolioSway {
                        id: sway
                        page: scene.page; seed: step.index; size: scene.size
                        w: label.width; h: label.height; landed: step.shown; rise: 0.6; drift: 0.8
                    }
                    x: scene.size * 0.18
                    // Drops onto its tread.
                    y: -height / 2 - (1 - step.t) * scene.size * 0.7
                    sungWord: step.modelData
                    tone: scene.ink
                    opacity: Math.min(1, step.t * 1.6) * step.weight
                }
                // Tread, then the riser to the next.
                Rectangle {
                    visible: !(scene.awaiting && step.index === 0)
                    y: scene.size * 0.52
                    x: scene.way > 0 ? 0 : step.width - width
                    width: step.width * Math.min(1, step.t * 1.4)
                    height: Math.max(1.5, scene.size * 0.045)
                    color: scene.ink
                }
                Rectangle {
                    readonly property real run: Math.max(0, step.t * 2 - 1) * scene.rise
                    visible: step.index < scene.words.length - 1
                    x: (scene.way > 0 ? step.width : 0) - width / 2
                    y: scene.size * 0.52 + (scene.climb < 0 ? -run : 0)
                    width: Math.max(1.5, scene.size * 0.045)
                    height: run
                    color: scene.ink
                }
            }
        }
    }
}
