import QtQuick
import "../../common"

// The blow of each word being sung, running out through the rest of the line.
// The last two are kept, so that a fast line does not cut one off.
Item {
    id: knock
    required property var scene
    readonly property real lasts: 1.1
    property real first: lasts
    property real second: lasts
    property int firstAt: 0
    property int secondAt: 0
    property bool turn: false
    readonly property bool still: first >= lasts && second >= lasts
    readonly property real force: Math.min(1.25, scene.page.moveStrength) * (1 - 0.4 * scene.quick)

    Connections {
        target: knock.scene
        function onSungChanged() {
            if (knock.scene.sung < 1 || knock.scene.leaving || !Appearance.animationsEnabled)
                return;
            knock.turn = !knock.turn;
            if (knock.turn) {
                knock.firstAt = knock.scene.sung - 1;
                one.restart();
            } else {
                knock.secondAt = knock.scene.sung - 1;
                two.restart();
            }
        }
    }
    NumberAnimation { id: one; target: knock; property: "first"; from: 0; to: knock.lasts; duration: knock.lasts * 1000 }
    NumberAnimation { id: two; target: knock; property: "second"; from: 0; to: knock.lasts; duration: knock.lasts * 1000 }

    function wave(time: real, far: real): real {
        const t = time - far * 0.06;
        return t <= 0 || time >= knock.lasts ? 0 : Math.exp(-5 * t - 0.42 * far) * Math.sin(11 * t) * 1.75;
    }
    // At word `at`, or a letter that is `on` of a word along: about -0.3..1.
    function felt(at: real): real {
        return knock.still ? 0 : knock.force * (knock.wave(knock.first, Math.abs(at - knock.firstAt)) + knock.wave(knock.second, Math.abs(at - knock.secondAt)));
    }
}
