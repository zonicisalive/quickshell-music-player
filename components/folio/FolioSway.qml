import QtQuick
import "../../common"

// The give in a word: it lands on a soft spring, running a little past its place
// and back, then hangs there drifting very slightly. Used as an item's transform.
Matrix4x4 {
    id: sway
    required property var page
    // Tells words apart, so no two move together.
    property int seed: 0
    property real size: 20
    property real w: 0
    property real h: 0
    property bool landed: true
    // How far it drops in, and how far it drifts once there; 1 is the usual.
    property real rise: 1
    property real drift: 1

    readonly property real strength: page.moveStrength
    property real spring: landed ? 0 : 1
    Behavior on spring {
        enabled: Appearance.animationsEnabled && sway.strength > 0
        SpringAnimation { spring: 2; damping: 0.18; epsilon: 0.015 }
    }

    matrix: {
        const clock = page.drift, reach = size * drift * strength;
        const drop = strength > 0 ? spring * rise : 0;
        const x = Math.sin(clock * 0.9 + seed * 1.7) * reach * 0.02;
        const y = Math.sin(clock * 1.2 + seed * 2.4) * reach * 0.034 + drop * size * 0.32;
        const roll = (Math.sin(clock * 0.75 + seed * 3.1) * 0.8 * drift * strength
            + drop * (seed % 2 ? 5 : -5)) * Math.PI / 180;
        // Turned about its own middle.
        const c = Math.cos(roll), s = Math.sin(roll), mx = w / 2, my = h / 2;
        return Qt.matrix4x4(c, -s, 0, x + mx - c * mx + s * my,
                            s, c, 0, y + my - s * mx - c * my,
                            0, 0, 1, 0,
                            0, 0, 0, 1);
    }
}
