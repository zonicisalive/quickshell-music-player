pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Rush: the line stands still while lines of speed tear past behind it, in a
// spurt for every word that is hit.
FolioScene {
    id: scene
    readonly property real lean: (Folio.noise(lineIndex, 3) < 0.5 ? -1 : 1) * 4
    property real knock: 0
    onSungChanged: if (sung > 0 && Appearance.animationsEnabled) jolt.restart()
    SpringAnimation { id: jolt; target: scene; property: "knock"; from: 1; to: 0; spring: 6; damping: 0.28; epsilon: 0.01 }
    leaveDuration: 260
    shapeTone: rows.longest === 0 ? page.accentFor(ink) : ink
    function arrival(): var { return rows.shapeOf(0, false, lean); }
    function departure(): var { return rows.shapeOf(Math.max(0, sung - 1), false, lean); }
    property real spurt: sung
    Behavior on spurt { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

    ShaderEffect {
        readonly property real spare: scene.width * 0.08
        x: -spare
        y: -scene.page.stageTop - spare
        width: scene.width + 2 * spare
        height: scene.page.height + 2 * spare
        opacity: 1 - scene.leaveT
        fragmentShader: "rush.qsb"
        property size size: Qt.size(width, height)
        property color ink: scene.ink
        // Kept clear for the words.
        property point middle: Qt.point(width / 2, scene.height / 2 - y)
        property point clear: Qt.point(scene.width * 0.38 + scene.height * 0.05, scene.height * 0.36)
        property real run: scene.page.clock * 0.55 + scene.spurt * 0.22
        property real seed: scene.lineIndex % 32
    }

    FolioRows {
        id: rows
        scene: scene
        catches: true
        accents: true
        anchors.centerIn: parent
        width: scene.width * 0.76
        height: scene.height * 0.64
        rotation: scene.lean
        scale: 1 + 0.4 * scene.leaveT + 0.03 * scene.knock
        opacity: 1 - scene.leaveT
    }
}
