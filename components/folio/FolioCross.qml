import QtQuick
import "folio.js" as Folio
import "cross.js" as Cross

// Takes the page from one scene to the next where either is a 3D one; see cross.js.
// A drawn scene goes as the sheet it is on. If the page changes tone as well, the
// next scene's side of the crease is of the new one.
Item {
    id: cross
    z: 2
    required property var page
    readonly property alias running: run.running
    property string last: ""
    property var old: null
    property var next: null
    // The scene last brought in, while the wall behind it clears.
    property var front: null
    property bool flips: false
    property color paper: "black"
    property var way: null
    property real t: 0
    property real lean: 1
    signal done(bool flipped)

    readonly property real distance: Math.max(width, height) * 1.1
    // Off quickly, and there early: the next line is about to be sung.
    readonly property var ease: [0.3, 0.05, 0.1, 1, 1, 1]
    property real e: 0

    function start(old: Item, next: Item, from: string, line: int, flips: bool, time: int): void {
        cross.finish();
        const way = Cross.pick(from, line, cross.last, flips, time < 450, !old.spatial || !next.spatial);
        cross.last = way.name;
        cross.way = Cross.ways[way.name](way.side);
        cross.lean = Math.min(1.2, page.cameraStrength) * (time < 450 ? 0.4 : 1);
        cross.old = old;
        cross.next = next;
        cross.flips = flips;
        cross.paper = page.paperFor(next.dark);
        wall.opacity = 1;
        run.time = time;
        cross.t = cross.e = 0;
        cross.place();
        run.start();
    }
    // Be there at once.
    function finish(): void {
        run.stop();
        if (cross.way)
            cross.end();
        clear.stop();
        cross.settle();
    }
    // The wall is gone, and the scene in front of it needn't be any more.
    function settle(): void {
        wall.opacity = 0;
        if (cross.front?.slot)
            cross.front.slot.z = 0;
        cross.front = null;
    }
    function end(): void {
        const flipped = cross.flips;
        cross.way = null;
        if (cross.next) {
            cross.next.slot.sheet = null;
            cross.next.slot.cut = null;
            // A drawn scene may have a `travel` of its own.
            if (cross.next.spatial)
                cross.next.travel = null;
            cross.front = cross.next;
            cross.next.slot.shown = 1;
        }
        cross.old?.slot?.destroy();
        cross.old = cross.next = null;
        cross.done(flipped);
        // The page behind it is of that tone by now; its folds come up through it.
        if (flipped)
            clear.start();
        else
            cross.settle();
    }
    function onScreen(p: var): var {
        const k = cross.distance / Math.max(cross.distance * 0.05, cross.distance - p.z);
        return { x: cross.width / 2 + p.x * k, y: cross.height / 2 + p.y * k };
    }
    function carry(scene: Item, m: var): void {
        if (scene.spatial) {
            scene.travel = m;
            scene.settle();
        } else
            scene.slot.sheet = Folio.chain([Folio.lens(cross.distance, cross.width / 2, cross.height / 2), m, Folio.moved(-cross.width / 2, -cross.height / 2, 0)]);
    }
    function place(): void {
        if (!cross.way)
            return;
        const at = cross.way(cross.e, { W: cross.width, H: cross.height, D: cross.distance, lean: cross.lean }), e = cross.e;
        if (cross.old) {
            cross.old.parting = cross.t;
            cross.carry(cross.old, at.old);
            cross.old.slot.z = at.through ? 4 : 1;
            cross.old.slot.shown = 1 - Cross.soft((e - (at.through ? 0.2 : at.away ? 0.4 : 0.72)) / (at.through ? 0.24 : at.away ? 0.35 : 0.2));
        }
        if (cross.next) {
            cross.carry(cross.next, at.next);
            cross.next.slot.z = 3;
            cross.next.slot.shown = at.away ? 1 : Cross.soft((e - (at.through ? 0.32 : 0.02)) / 0.3);
        }
        crease.visible = at.line !== undefined;
        gate.visible = cross.flips && at.gate === true;
        if (at.line) {
            const a = cross.onScreen(at.line[0]), b = cross.onScreen(at.line[1]);
            crease.x = (a.x + b.x) / 2;
            crease.y = (a.y + b.y) / 2;
            // Its right is the next scene's side.
            let angle = Math.atan2(b.y - a.y, b.x - a.x) * 180 / Math.PI - 90;
            const r = angle * Math.PI / 180;
            if (at.to[0] * Math.cos(r) + at.to[1] * Math.sin(r) < 0)
                angle += 180;
            crease.rotation = angle;
            // Neither reaches into the other's room.
            const all = crease.far;
            if (cross.next)
                cross.next.slot.cut = { x: crease.x, y: crease.y, angle: angle, w: all, h: all };
            if (cross.old)
                cross.old.slot.cut = { x: crease.x, y: crease.y, angle: angle + 180, w: all, h: all };
            crease.shade = Math.sin(Math.PI * Math.min(1, e));
        }
        if (at.gate) {
            const lens = Folio.lens(cross.distance, cross.width / 2, cross.height / 2);
            const open = Cross.soft(e * 3.2);
            gate.m = Folio.chain([lens, at.next, Folio.moved(0, 0, -2), Folio.scaled(0.02 + 0.98 * open)]);
            if (cross.next && cross.flips) {
                // The opening, near enough, as a box.
                const m = gate.m, spot = (x, y) => {
                    const w = m[12] * x + m[13] * y + m[15];
                    return { x: (m[0] * x + m[1] * y + m[3]) / w, y: (m[4] * x + m[5] * y + m[7]) / w };
                };
                const left = spot(-gate.width / 2, 0), right = spot(gate.width / 2, 0), top = spot(0, -gate.height / 2), foot = spot(0, gate.height / 2);
                cross.next.slot.cut = { x: left.x, y: left.y, angle: Math.atan2(right.y - left.y, right.x - left.x) * 180 / Math.PI,
                    w: Math.hypot(right.x - left.x, right.y - left.y), h: Math.hypot(foot.x - top.x, foot.y - top.y) };
            }
        }
    }
    onEChanged: place()

    NumberAnimation {
        id: run
        property int time: 800
        target: cross; property: "t"; from: 0; to: 1; duration: run.time
        onFinished: cross.end()
    }
    onTChanged: cross.e = bend.valueAt(cross.t)
    QtObject {
        id: bend
        // The height of the curve `ease` at u.
        function valueAt(u: real): real {
            if (u <= 0 || u >= 1)
                return u <= 0 ? 0 : 1;
            const c = cross.ease;
            let lo = 0, hi = 1, s = u;
            for (let i = 0; i < 14; i++) {
                s = (lo + hi) / 2;
                const x = 3 * (1 - s) * (1 - s) * s * c[0] + 3 * (1 - s) * s * s * c[2] + s * s * s;
                if (x < u)
                    lo = s;
                else
                    hi = s;
            }
            return 3 * (1 - s) * (1 - s) * s * c[1] + 3 * (1 - s) * s * s * c[3] + s * s * s;
        }
    }
    NumberAnimation { id: clear; target: wall; property: "opacity"; to: 0; duration: 320; onFinished: cross.settle() }

    Item {
        id: wall
        anchors.fill: parent

        // From the crease on, and the corner's shade on either side of it.
        Item {
            id: crease
            property real shade: 0
            readonly property real far: Math.max(cross.width, cross.height) * 3
            visible: false
            Rectangle {
                visible: cross.flips
                y: -crease.far / 2
                width: crease.far
                height: crease.far
                antialiasing: true
                color: cross.paper
            }
            Rectangle {
                y: -crease.far / 2
                width: cross.width * 0.3
                height: crease.far
                opacity: 0.2 * crease.shade
                gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "black" } GradientStop { position: 1; color: "transparent" } }
            }
            Rectangle {
                x: -width
                y: -crease.far / 2
                width: cross.width * 0.2
                height: crease.far
                opacity: 0.12 * crease.shade
                gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: "black" } }
            }
        }
        // An opening, which the camera goes through.
        Rectangle {
            id: gate
            property var m: Folio.moved(0, 0, 0)
            visible: false
            width: cross.width * 1.4
            height: cross.height * 1.5
            radius: height * 0.06
            antialiasing: true
            color: cross.paper
            transform: Matrix4x4 {
                matrix: {
                    const m = Folio.chain([gate.m, Folio.moved(-gate.width / 2, -gate.height / 2, 0)]);
                    return Qt.matrix4x4(m[0], m[1], 0, m[3], m[4], m[5], 0, m[7], 0, 0, 1, 0, m[12], m[13], 0, m[15]);
                }
            }
        }
    }
}
