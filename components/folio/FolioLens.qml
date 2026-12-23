pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio
import "kit.js" as Kit

// Plays the scenes in kit.js seen through a lens: the line is set as a plain
// block, and one shader bends it, most where a word has just been sung.
FolioScene {
    id: scene
    required property string kind
    readonly property var recipe: Kit.lens[kind]
    readonly property var act: Kit.acts[kind] ?? ({})
    readonly property var way: Kit.along(act.path, (page.take + 1) / 2)
    readonly property real vigour: Math.min(1.25, page.moveStrength) * (1 - 0.45 * quick)
    readonly property string face: recipe.face
    readonly property var set: Kit.sets[recipe.set ?? "stack"]
    readonly property bool steady: quick > 0.3
    leaveDuration: 420

    layout: Folio.fit(
        words.map(word => page.room(face, word)),
        width * page.fill * 0.86 * set.wide, height * page.fill * 0.8 * set.tall,
        { gap: 0.28, lead: 1.14, center: set.center, rtl: Folio.isRtl(words),
          weights: set.grand ? Folio.emphasis(words) : undefined, maxSize: height * 0.33 * page.textScale })

    readonly property var spot: layout.words[Math.max(0, sung - 1)] ?? nowhere
    // Where the last word came, for the lens to go to.
    property real eyeX: (width - layout.width) / 2 + spot.x + spot.w / 2
    property real eyeY: (height - layout.height) / 2 + spot.y + spot.h / 2
    readonly property bool travels: Appearance.animationsEnabled && scene.recipe.mode === 2
    Behavior on eyeX { enabled: scene.travels; SpringAnimation { spring: 2.6; damping: 0.34; epsilon: 0.3 } }
    Behavior on eyeY { enabled: scene.travels; SpringAnimation { spring: 2.6; damping: 0.34; epsilon: 0.3 } }
    // 1 as a word lands, then settling.
    property real fresh: 0
    onSungChanged: if (scene.sung > 0 && Appearance.animationsEnabled) settle.restart()
    NumberAnimation { id: settle; target: scene; property: "fresh"; from: 1; to: 0; duration: 620; easing.type: Easing.OutCubic }

    FolioKnock { id: knock; scene: scene }

    Item {
        id: sheet
        anchors.fill: parent

        Item {
            anchors.centerIn: parent
            width: scene.layout.width
            height: scene.layout.height

            Repeater {
                model: scene.words
                FolioText {
                    required property var modelData
                    required property int index
                    readonly property var spot: scene.layout.words[index] ?? scene.nowhere
                    readonly property bool lit: scene.sung > index
                    page: scene.page
                    face: scene.face
                    size: spot.size
                    sungWord: modelData
                    tone: scene.ink
                    text: scene.page.shape(scene.face, modelData.text)
                    readonly property var hit: scene.act.hit ?? ({})
                    readonly property real felt: knock.felt(index)
                    x: spot.x + (hit.x ?? 0) * felt * size
                    y: spot.y + (hit.y ?? 0) * felt * size
                    scale: 1 + (hit.s ?? 0) * felt
                    rotation: (hit.r ?? 0) * felt
                    height: spot.h
                    opacity: lit ? 1 : scene.steady ? 0.4 : 0
                    Behavior on opacity { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 150 } }
                }
            }
        }
    }

    ShaderEffect {
        anchors.fill: parent
        opacity: 1 - scene.leaveT * scene.leaveT
        // The view goes along the line, the lens with it.
        scale: 1 + (scene.way[3] - 1) * scene.vigour
        rotation: scene.way[2] * scene.vigour * (scene.lineIndex % 2 ? -1 : 1)
        transform: Translate { x: scene.way[0] * scene.layout.size * scene.vigour; y: scene.way[1] * scene.layout.size * scene.vigour }
        fragmentShader: "lens.qsb"
        property var source: ShaderEffectSource { sourceItem: sheet; hideSource: true; visible: false }
        property size size: Qt.size(width, height)
        property point eye: Qt.point(scene.eyeX, scene.eyeY)
        // A second one that wanders over the line all the while.
        property point other: Qt.point(width / 2 + scene.layout.width * 0.46 * Math.sin(scene.page.drift * 1.05 + scene.lineIndex),
            height / 2 + scene.layout.height * 0.4 * Math.sin(scene.page.drift * 1.63 + scene.lineIndex * 2))
        property real roam: (scene.act.roam ?? 0) * scene.vigour
        property int mode: scene.recipe.mode
        // How much there is everywhere, and more round the newest word.
        property real stay: scene.recipe.stay * (1 - 0.6 * scene.quick) + scene.recipe.come * scene.leaveT * 0.8
        property real come: scene.recipe.come * scene.fresh * (1 - 0.6 * scene.quick)
        property real em: scene.layout.size
        property real time: scene.page.drift
        property color accent: scene.page.accentFor(scene.ink)
    }
}
