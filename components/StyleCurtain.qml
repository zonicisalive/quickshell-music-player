import QtQuick
import "../common"

// The chosen lyrics style, a moment late: the old look goes out first, then
// the name changes, then the new look comes in. Whatever is drawn in that
// style should follow `shown`.
Item {
    id: curtain
    readonly property string wanted: Config.options?.media?.lyricsStyle ?? "default"
    property string name: ""
    property real shown: 1
    readonly property alias changing: change.running

    Component.onCompleted: curtain.name = curtain.wanted
    onWantedChanged: {
        // Still being made; it is given its name below.
        if (curtain.name === "")
            return;
        if (!Appearance.animationsEnabled) {
            change.stop();
            curtain.shown = 1;
            curtain.name = curtain.wanted;
        } else {
            change.restart();
        }
    }
    SequentialAnimation {
        id: change
        NumberAnimation { target: curtain; property: "shown"; to: 0; duration: 190; easing.type: Easing.InQuad }
        ScriptAction { script: curtain.name = curtain.wanted }
        // Time for the new one to set itself up.
        PauseAnimation { duration: 60 }
        NumberAnimation { target: curtain; property: "shown"; to: 1; duration: 420; easing.type: Easing.OutCubic }
    }
}
