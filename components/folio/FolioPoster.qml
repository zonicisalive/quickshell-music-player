import QtQuick
import "../../common"
import "folio.js" as Folio

// Poster: the whole line at once, packed into strips from edge to edge of a
// leaning sheet. The strips slam in from either side, and ink runs along them
// with the voice, turning every word over as it passes.
FolioScene {
    id: scene
    readonly property real lean: (Folio.noise(lineIndex, 6) < 0.5 ? -1 : 1) * (2 + 3 * Folio.noise(lineIndex, 7))
    leaveDuration: 230
    // After itself, the new strips push the old ones off, close behind them.
    property alias together: rows.together
    // The strip being sung goes on to the next scene, and one of the last scene's
    // blocks comes to be the first strip here.
    shapeTone: (lineIndex % 3 === 1) ? page.accentFor(ink) : ink
    function arrival(): var { return rows.shapeOf(0, true, lean); }
    function departure(): var { return rows.shapeOf(Math.max(0, sung - 1), true, lean); }
    property real apart: 1
    NumberAnimation on apart { from: 1; to: 0; duration: Appearance.animationsEnabled ? scene.leaveDuration : 0; easing.type: Easing.InOutCubic }
    // Every word gives the sheet a small knock.
    property real knock: 0
    onSungChanged: if (sung > 0 && Appearance.animationsEnabled) jolt.restart()
    SpringAnimation { id: jolt; target: scene; property: "knock"; from: 1; to: 0; spring: 6; damping: 0.3; epsilon: 0.01 }

    FolioRows {
        id: rows
        scene: scene
        catches: true
        bars: true
        anchors.centerIn: parent
        // A little over the edges, so the strips are cut by the page.
        width: scene.width * 1.12
        inset: scene.width * 0.085
        height: scene.height * 0.9
        // Out the far side, as the next line's strips come in from the near one.
        apart: scene.apart - scene.leaveT
        rotation: scene.lean + (scene.sung % 2 ? 0.5 : -0.5) * scene.knock
        scale: 1 + 0.012 * scene.knock
    }
}
