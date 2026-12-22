pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Hairlines that streak across the page once, on a shared slant.
Item {
    id: streaks
    property int seed: 0
    property color color: "black"
    property int count: 4
    clip: true

    Repeater {
        model: Appearance.animationsEnabled ? streaks.count : 0

        Rectangle {
            id: streak
            required property int index
            readonly property real slant: Folio.noise(streaks.seed, 1) < 0.5 ? 58 : -58
            readonly property real reach: Math.max(streaks.width, streaks.height) * 1.3
            property real t: 0
            readonly property real along: (t - 0.5) * reach
            width: streaks.height * (0.12 + 0.3 * Folio.noise(streaks.seed, index + 20))
            height: 1
            antialiasing: true
            color: streaks.color
            x: streaks.width * Folio.noise(streaks.seed, index + 10) + along * Math.cos(slant * Math.PI / 180) - width / 2
            y: streaks.height / 2 + along * Math.sin(slant * Math.PI / 180)
            rotation: slant
            opacity: Math.sin(Math.PI * t)

            SequentialAnimation on t {
                PauseAnimation { duration: 90 + 420 * Folio.noise(streaks.seed, streak.index + 30) }
                NumberAnimation { from: 0; to: 1; duration: 900 + 700 * Folio.noise(streaks.seed, streak.index + 40); easing.type: Easing.InOutSine }
            }
        }
    }
}
