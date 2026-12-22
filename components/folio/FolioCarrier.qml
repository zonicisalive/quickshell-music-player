import QtQuick
import "../../common"

// A shape that belongs to two scenes: the last one's box, ring, band or rule,
// changing on its way into the next one's. Shapes are given in stage pixels as
// { cx, cy, w, h, angle, radius, ink, alpha }, where `ink` is how much of the
// shape is filled, inwards from its edge: 1 solid, near 0 an outline.
Item {
    id: carrier
    anchors.fill: parent

    property color color: "black"
    // What it was in the last scene.
    property color old: color
    readonly property color tone: Qt.rgba(old.r + (color.r - old.r) * k, old.g + (color.g - old.g) * k, old.b + (color.b - old.b) * k, 1)
    property var from: null
    property var to: null
    property real k: 1
    property bool busy: false
    signal landed()

    function carry(from: var, to: var, time: int): void {
        run.stop();
        go.duration = time;
        carrier.from = from;
        // The short way round.
        let angle = to.angle;
        while (angle - from.angle > 90) angle -= 180;
        while (angle - from.angle < -90) angle += 180;
        carrier.to = Object.assign({}, to, { angle: angle });
        carrier.k = 0;
        carrier.busy = true;
        run.start();
    }
    function cancel(): void {
        run.stop();
        carrier.busy = false;
    }
    function between(key: string): real {
        return carrier.from && carrier.to ? carrier.from[key] + (carrier.to[key] - carrier.from[key]) * carrier.k : 0;
    }

    SequentialAnimation {
        id: run
        NumberAnimation { id: go; target: carrier; property: "k"; from: 0; to: 1; duration: 400; easing.type: Easing.OutQuint }
        ScriptAction {
            script: {
                carrier.busy = false;
                carrier.landed();
            }
        }
    }

    Rectangle {
        visible: carrier.busy
        width: Math.max(1, carrier.between("w"))
        height: Math.max(1, carrier.between("h"))
        x: carrier.between("cx") - width / 2
        y: carrier.between("cy") - height / 2
        rotation: carrier.between("angle")
        radius: Math.min(width, height) / 2 * carrier.between("radius")
        opacity: carrier.between("alpha")
        antialiasing: true
        // Filled outright when solid: a border alone leaves a seam down the middle.
        color: carrier.between("ink") > 0.97 ? carrier.tone : "transparent"
        border.color: carrier.tone
        border.width: Math.max(1, Math.min(width, height) / 2 * carrier.between("ink"))
    }
}
