pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Solid: a few words at a time as thick, solid letters that swing round to face
// you and are knocked away by the next. Fast words come more at a time, so
// there is always time to read them.
FolioScene {
    id: scene
    readonly property var ems: words.map(word => page.em("heavy", word.text))
    readonly property var parts: Folio.spells(words, ems, 1.1, 11)

    leaveDuration: 340

    Repeater {
        model: scene.parts

        Loader {
            id: part
            required property var modelData
            required property int index
            anchors.fill: parent
            readonly property bool come: scene.sung > modelData.first
            readonly property bool passed: scene.sung > modelData.last + 1
            property real t: come ? 1 : 0
            Behavior on t { enabled: Appearance.animationsEnabled; SpringAnimation { spring: 3.2; damping: 0.24; epsilon: 0.001 } }
            property real gone: passed ? 1 : 0
            Behavior on gone { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutQuad } }
            active: come && gone < 1
            // One for the whole body; the slices of it have to stay together.
            readonly property FolioActor actor: FolioActor {
                page: scene.page
                sungWord: scene.words[Math.max(part.modelData.first, Math.min(part.modelData.last, scene.sung - 1))]
            }
            readonly property var words: scene.words.slice(modelData.first, modelData.last + 1)
            readonly property var ems: scene.ems.slice(modelData.first, modelData.last + 1)
            readonly property bool rtl: Folio.isRtl(scene.words)
            readonly property real roomW: scene.width * scene.page.fill * 0.88
            readonly property real roomH: scene.height * 0.62
            readonly property real most: scene.height * 0.5 * scene.page.textScale
            z: index

            sourceComponent: FolioSpace {
                id: room
                readonly property int side: ((scene?.lineIndex ?? 0) + part.index) % 2 ? 1 : -1
                readonly property real away: Math.max(part.gone, scene?.leaveT ?? 1)
                // Kept, so that nothing here changes while the scene is taken down.
                readonly property var layout: Folio.fit(part.ems, part.roomW, part.roomH, {
                    gap: 0.28, lead: 1.0, maxSize: part.most, center: true, rtl: part.rtl
                })
                readonly property real size: Math.max(1, layout.size)
                readonly property real thick: size * 0.3
                readonly property int slices: Math.max(8, Math.min(20, Math.ceil(thick / 2.4)))
                yaw: !scene ? 0 : Math.max(-84, Math.min(84, side * (20 + 6 * Math.sin(scene.page.clock * 0.9) * Math.min(1.4, scene.page.moveStrength)
                    + 58 * (1 - part.t)) - side * 50 * away))
                pitch: -8 + (1 - part.t) * 30 * side + away * 60
                roll: side * -4 + away * 14 * side + part.actor.tremble * 4
                zoom: !scene ? 1 : (0.45 + 0.55 * part.t) * (1 + 0.5 * (part.actor.wide - 1)) * (1 + 0.22 * part.actor.hit * part.actor.force) * (1 + 0.05 * scene.page.pulse) * (1 - 0.4 * away)
                // Up from below as the one before goes off over it, not through it.
                aimY: (away * 0.85 - (1 - part.t) * 0.62) * (scene?.height ?? 0)
                opacity: Math.min(1, part.t * 3) * (1 - away)

                // Slices from the back to the front, close enough together to
                // read as one body.
                Repeater {
                    model: room.slices
                    FolioPlane {
                        space: room
                        id: slice
                        required property int index
                        readonly property int count: room.slices
                        readonly property bool face: index === count - 1
                        width: Math.max(1, room.layout.width)
                        height: Math.max(1, room.layout.height)
                        place: Folio.moved(0, 0, room.thick * ((index + 1) / count - 0.5))

                        Item {
                            anchors.fill: parent
                            Repeater {
                                model: part.words
                                FolioText {
                                    readonly property var spot: room.layout.words[index] ?? scene.nowhere
                                    readonly property bool lit: part.modelData.first + index < scene.sung
                                    required property var modelData
                                    required property int index
                                    page: scene.page
                                    face: "heavy"
                                    size: room.size
                                    text: scene.page.shape("heavy", modelData.text)
                                    x: spot.x
                                    y: spot.y
                                    height: spot.h
                                    // All there from the start to be read; each lights up on its beat.
                                    tone: slice.face ? (lit ? scene.ink : ColorUtils.mix(scene.ink, scene.paper, 0.62))
                                        : modelData.key && scene.page.accent !== null ? Qt.darker(scene.page.accentFor(scene.ink), 1.25 - 0.25 * slice.index / slice.count)
                                        : ColorUtils.mix(scene.ink, scene.paper, 0.42 + 0.12 * slice.index / slice.count)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
