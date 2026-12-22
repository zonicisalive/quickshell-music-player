pragma ComponentBehavior: Bound

import QtQuick
import "../../common"

// The words still to come, faint in their places, for lines sung so fast that
// there is no time to read each as it lands. Goes under a scene's own words,
// in the block they are laid out in.
Repeater {
    id: ahead
    required property var host
    property string face: "heavy"
    property color tone: host.ink
    // Room a scene leaves at the start of a word, in ems.
    property real inset: 0
    model: host.quick > 0 ? host.words : []

    FolioText {
        required property var modelData
        required property int index
        readonly property var spot: ahead.host.layout?.words[index] ?? ahead.host.nowhere
        page: ahead.host.page
        face: ahead.face
        size: spot.size
        text: ahead.host.page.shape(ahead.face, modelData.text)
        x: spot.x + ahead.inset * spot.size
        y: spot.y
        height: spot.h
        tone: ahead.tone
        // Stays until its word has landed on it.
        opacity: (index < ahead.host.sung ? 0 : ahead.host.faint(0)) * Math.max(0, 1 - ahead.host.leaveT * 3)
        Behavior on opacity {
            enabled: Appearance.animationsEnabled && !ahead.host.leaving
            SequentialAnimation { PauseAnimation { duration: 170 } NumberAnimation { duration: 130 } }
        }
    }
}
