pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Toss: letters are thrown up from below one after another, drop onto their line
// with a squash, and at the end the floor goes from under them.
FolioScene {
    id: scene
    layout: Folio.fit(
        words.map(word => page.em("heavy", word.text)),
        width * page.fill, height * page.fill * 0.8,
        { gap: 0.28, lead: 1.04, center: true, rtl: Folio.isRtl(words), maxSize: height * 0.38 * page.textScale })
    leaveDuration: 560
    readonly property real above: (height - layout.height) / 2

    Item {
        anchors.centerIn: parent
        width: scene.layout.width
        height: scene.layout.height

        FolioAhead { host: scene;  }
        Repeater {
            model: scene.words

            Item {
                id: word
                required property var modelData
                required property int index
                readonly property var spot: scene.layout.words[index] ?? scene.nowhere
                readonly property bool lit: index < scene.sung
                readonly property string text: scene.page.shape("heavy", modelData.text)
                readonly property var letters: Folio.isRtl([modelData]) ? [text] : Folio.letters(text)
                x: spot.x
                y: spot.y
                width: spot.w
                height: spot.h

                Repeater {
                    model: word.letters

                    FolioText {
                        id: letter
                        required property string modelData
                        required property int index
                        readonly property int seed: word.index * 13 + index
                        // 1 down below the page, 0 where it belongs, under 0 above that.
                        property real high: 1
                        property real squash: 0
                        readonly property bool lit: word.lit
                        onLitChanged: if (lit) fall.start()
                        Component.onCompleted: {
                            if (lit && (scene.sung > word.index + 1 || !Appearance.animationsEnabled))
                                high = 0;
                            else if (lit)
                                fall.start();
                        }
                        SequentialAnimation {
                            id: fall
                            PauseAnimation { duration: Math.min(260, letter.index * 28) }
                            NumberAnimation { target: letter; property: "high"; to: -letter.over; duration: Appearance.animationsEnabled ? 230 : 0; easing.type: Easing.OutQuad }
                            NumberAnimation { target: letter; property: "high"; to: 0; duration: Appearance.animationsEnabled ? 90 : 0; easing.type: Easing.InQuad }
                            ScriptAction { script: if (Appearance.animationsEnabled) settle.start() }
                        }
                        // It gives as it hits, hops, and comes to rest.
                        SpringAnimation { id: settle; target: letter; property: "squash"; from: 1; to: 0; spring: 4.6; damping: 0.17; epsilon: 0.004 }

                        readonly property real below: scene.height - scene.above - word.y + size * 0.3
                        // How far past its place it goes, as a share of that.
                        readonly property real over: size * 0.2 / Math.max(1, below)

                        // Lets go one after another, from anywhere in the line.
                        readonly property real gone: Math.max(0, Math.min(1, scene.leaveT * 1.6 - 0.6 * Folio.noise(seed, 5)))
                        readonly property real lean: (Folio.noise(seed + scene.lineIndex, 6) - 0.5) * 2

                        page: scene.page
                        face: "heavy"
                        size: word.spot.size
                        text: modelData
                        // Measured with what is before it, to keep the kerning.
                        x: index === 0 ? 0 : (scene.page.em("heavy", word.letters.slice(0, index + 1).join("")) - scene.page.em("heavy", modelData)) * size
                        height: word.height
                        tone: word.modelData.key ? scene.page.accentFor(scene.ink) : scene.ink
                        visible: high < 1 && gone < 1
                        opacity: Math.min(1, (1 - high) * 4) * (1 - gone * gone)
                        transform: Matrix4x4 {
                            matrix: {
                                if (!scene)
                                    return Qt.matrix4x4();
                                const S = letter.size, k = letter.squash;
                                const sx = 1 + 0.16 * k, sy = 1 - 0.24 * k;
                                const fall = letter.gone * letter.gone;
                                const roll = letter.lean * (0.5 * letter.high + 0.05 * k + 1.6 * fall);
                                const c = Math.cos(roll), s = Math.sin(roll);
                                // Pressed down against the line it stands on.
                                const ox = letter.width / 2, oy = letter.height * 0.84;
                                const drift = Math.sin(scene.page.clock * 1.1 + letter.seed * 1.9) * S * 0.014 * scene.page.moveStrength;
                                const x = letter.lean * S * 0.5 * fall;
                                const y = letter.high * letter.below - Math.max(0, -k) * S * 0.5 + drift
                                    + fall * (scene.height - scene.above - word.y + S * 0.4);
                                return Qt.matrix4x4(c * sx, -s * sy, 0, ox - c * sx * ox + s * sy * oy + x,
                                                    s * sx, c * sy, 0, oy - s * sx * ox - c * sy * oy + y,
                                                    0, 0, 1, 0, 0, 0, 0, 1);
                            }
                        }
                    }
                }
            }
        }
    }
}
