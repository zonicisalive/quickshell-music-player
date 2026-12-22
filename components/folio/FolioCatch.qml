import QtQuick
import "../../common"

// Takes over a block that the last scene handed on (see FolioCarrier): it is
// there the moment the block lands, and draws off to the side to bare what lies
// under it. Put over a word or a strip.
Rectangle {
    id: block
    required property var scene
    property bool rtl: false
    property real still: 0
    property bool caught: false
    readonly property bool awaiting: block.scene?.awaiting ?? false
    onAwaitingChanged: {
        if (awaiting)
            caught = true;
        else if (caught && Appearance.animationsEnabled)
            draw.start();
    }
    NumberAnimation { id: draw; target: block; property: "still"; from: 1; to: 0; duration: 170; easing.type: Easing.OutCubic }
    transform: Scale { origin.x: block.rtl ? 0 : block.width; xScale: block.still }
    visible: still > 0
    antialiasing: true
}
