pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// How the page changes tone: the new colour washes over the old in one of
// several soft-edged ways, then done() is raised and the cover clears off the new page.
Item {
    id: cover
    clip: true

    property color color: "black"
    property int seed: 0
    readonly property var ways: ["left", "iris", "slats", "wedge", "up", "doors", "tiles", "right", "blinds", "down"]
    property string way: "left"
    property real t: 0
    // Long enough to be watched, not a flash.
    property int time: 820
    signal done()

    // The shape a "grow" starts from, in this item's pixels.
    property var from: null

    // `way` is one of `ways`, "grow" (with `from`), or "" to have one picked.
    // It sets off after `delay` ms.
    function start(seed: int, way: string, from: var, delay: int): void {
        run.stop();
        cover.seed = seed;
        cover.from = from ?? null;
        cover.way = way || cover.ways[Math.floor(Folio.noise(seed, 12) * cover.ways.length)];
        cover.t = 0;
        cover.opacity = 1;
        before.duration = delay;
        run.start();
    }
    // Drop whatever is under way.
    function cancel(): void {
        run.stop();
        cover.opacity = 0;
    }

    opacity: 0
    visible: opacity > 0

    SequentialAnimation {
        id: run
        PauseAnimation { id: before; duration: 0 }
        NumberAnimation { target: cover; property: "t"; from: 0; to: 1; duration: cover.time; easing.type: Easing.InOutSine }
        ScriptAction { script: cover.done() }
        NumberAnimation { target: cover; property: "opacity"; to: 0; duration: 420 }
    }

    // Progress of one of several pieces that start one after another.
    function part(at: real): real {
        return Math.max(0, Math.min(1, cover.t * 2 - at));
    }

    // A wash with a long soft edge in front of it.
    Item {
        id: wash
        visible: ["left", "right", "up", "down"].includes(cover.way)
        readonly property bool upright: cover.way === "up" || cover.way === "down"
        readonly property bool ahead: cover.way === "left" || cover.way === "down"
        readonly property real length: upright ? cover.height : cover.width
        readonly property real feather: length * 0.45
        readonly property real edge: feather / Math.max(1, length + feather)
        readonly property color clear: Qt.alpha(cover.color, 0)
        width: upright ? cover.width : cover.width + feather
        height: upright ? cover.height + feather : cover.height
        x: cover.way === "left" ? width * (cover.t - 1) : cover.way === "right" ? cover.width - width * cover.t : 0
        y: cover.way === "down" ? height * (cover.t - 1) : cover.way === "up" ? cover.height - height * cover.t : 0
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: wash.upright ? Gradient.Vertical : Gradient.Horizontal
                GradientStop { position: 0; color: wash.ahead ? cover.color : wash.clear }
                GradientStop { position: wash.ahead ? 1 - wash.edge : wash.edge; color: cover.color }
                GradientStop { position: 1; color: wash.ahead ? wash.clear : cover.color }
            }
        }
    }

    // The last scene's own shape swells until it is the page, or a circle opens
    // from the middle. Fainter, larger copies soften its edge.
    Repeater {
        model: cover.way === "grow" || cover.way === "iris" ? 6 : 0
        Rectangle {
            required property int index
            readonly property var from: cover.way === "grow" && cover.from ? cover.from
                : ({ cx: cover.width / 2, cy: cover.height / 2, w: 0, h: 0, angle: 0, radius: 1 })
            readonly property real reach: Math.hypot(cover.width, cover.height) * (from.radius > 0 ? 1.15 : 2.1)
            readonly property real halo: index * reach * 0.05 * Math.min(1, cover.t * 3)
            color: cover.color
            opacity: index === 0 ? 1 : 0.24
            antialiasing: true
            width: from.w + (reach - from.w) * cover.t * cover.t + halo
            height: from.h + (reach - from.h) * cover.t * cover.t + halo
            radius: Math.min(width, height) / 2 * from.radius
            rotation: from.angle * (1 - cover.t)
            x: from.cx + (cover.width / 2 - from.cx) * cover.t - width / 2
            y: from.cy + (cover.height / 2 - from.cy) * cover.t - height / 2
        }
    }

    Rectangle {
        id: wedge
        visible: cover.way === "wedge"
        readonly property real diagonal: Math.hypot(cover.width, cover.height) * 1.1
        color: cover.color
        opacity: Math.min(1, cover.t * 1.6)
        antialiasing: true
        width: diagonal * 2
        height: diagonal * cover.t
        x: (cover.width - width) / 2
        y: (cover.height - diagonal) / 2
        transform: Rotation {
            origin.x: wedge.diagonal
            origin.y: wedge.diagonal / 2
            angle: Folio.noise(cover.seed, 13) < 0.5 ? 32 : -32
        }
    }

    Repeater {
        model: cover.way === "doors" ? 2 : 0
        Rectangle {
            required property int index
            color: cover.color
            opacity: Math.min(1, cover.t * 1.6)
            width: Math.ceil(cover.width / 2 * cover.t)
            height: cover.height
            x: index ? cover.width - width : 0
        }
    }

    Repeater {
        id: strips
        readonly property bool upright: cover.way === "slats"
        readonly property int pieces: 8
        model: cover.way === "slats" || cover.way === "blinds" ? pieces : 0
        Rectangle {
            required property int index
            readonly property real grown: cover.part(index / strips.pieces)
            color: cover.color
            opacity: grown
            x: strips.upright ? Math.floor(index * cover.width / strips.pieces) : 0
            y: strips.upright ? 0 : Math.floor(index * cover.height / strips.pieces)
            width: strips.upright ? Math.ceil(cover.width / strips.pieces) : cover.width
            height: strips.upright ? cover.height : Math.ceil(cover.height / strips.pieces)
        }
    }

    Repeater {
        id: tiles
        readonly property int columns: 8
        readonly property int lines: 5
        model: cover.way === "tiles" ? columns * lines : 0
        Rectangle {
            required property int index
            readonly property real cellW: cover.width / tiles.columns
            readonly property real cellH: cover.height / tiles.lines
            readonly property real grown: cover.part(Folio.noise(cover.seed, index + 30))
            color: cover.color
            opacity: grown
            x: Math.floor(index % tiles.columns * cellW)
            y: Math.floor(Math.floor(index / tiles.columns) * cellH)
            width: Math.ceil(cellW)
            height: Math.ceil(cellH)
        }
    }
}
