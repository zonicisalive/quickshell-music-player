pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio
import "stage.js" as Stage
import "plays.js" as Plays
import "cross.js" as Cross

// Plays the little 3D plays in stage.js and plays.js, which say where everything is from the
// time alone. draw() goes once a tick through all the things and puts them there;
// nothing is bound to anything that moves, or each would be worked out many times.
FolioScene {
    id: scene
    required property string kind
    readonly property var play: Stage.plays[kind] ?? Plays.plays[kind]
    readonly property string face: play.face
    spatial: true
    leaveDuration: 380
    opacity: 1 - leaveT * leaveT

    readonly property real start: words[0]?.t ?? 0
    // The words, some of them together; see `gather` in stage.js.
    readonly property var cues: !play.gather ? words : Folio.spells(words, words.map(word => page.em(face, word.text)), play.gather, 10).map(part => {
        const own = words.slice(part.first, part.last + 1), last = own[own.length - 1];
        if (own.length === 1)
            return own[0];
        const felt = own.find(word => word.feel);
        // On two lines where one would be long, as even as they go.
        const wides = own.map(word => page.em(face, word.text)), all = wides.reduce((sum, w) => sum + w + 0.3, -0.3);
        let cut = 0, least = all;
        for (let i = 1; i < own.length && all > 4.6; i++) {
            const first = wides.slice(0, i).reduce((sum, w) => sum + w + 0.3, -0.3), longest = Math.max(first, all - first - 0.3);
            if (longest < least) {
                least = longest;
                cut = i;
            }
        }
        return { text: own.map((word, i) => (i === 0 ? "" : i === cut ? "\n" : " ") + word.text).join(""), em: least, rows: cut > 0 ? 2 : 1, t: own[0].t, d: last.t + last.d - own[0].t, key: own.some(word => word.key),
            // One of them may show what it means; then all of them do.
            feel: felt?.feel, bits: felt?.bits, feelAt: felt?.t };
    })
    readonly property var cast: {
        const next = scene.page.lines[scene.lineIndex + 1]?.time ?? Number.POSITIVE_INFINITY;
        const last = scene.words[scene.words.length - 1];
        const over = last ? last.t + last.d - scene.start : 1, cues = scene.cues;
        return {
            n: cues.length, W: scene.width * scene.page.fill * 1.06, H: scene.height, U: Math.min(scene.height, scene.width * 0.62) * Math.min(1.15, scene.page.textScale),
            em: cues.map(word => word.em ?? scene.page.em(scene.face, word.text)), rows: cues.map(word => word.rows ?? 1), t: cues.map(word => word.t - scene.start), d: cues.map(word => word.d),
            end: Math.max(over, Math.min(over + 1.5, next - scene.start)), side: scene.lineIndex % 2 ? -1 : 1, seed: scene.lineIndex,
            rtl: Folio.isRtl(scene.words), quick: scene.quick
        };
    }
    // What is only trimming is left out where the page is kept light.
    readonly property var set: {
        if (cast.n < 1 || cast.W <= 0)
            return { things: [] };
        const all = play.build(cast);
        if (scene.page.light)
            all.things = all.things.filter(it => !it.fine);
        return all;
    }

    // The player tells the time in steps; between them it runs on by itself.
    property real time: page.pos
    property real ran: page.drift
    readonly property var shelf: things
    Connections {
        target: scene.page
        enabled: scene.visible
        function onDriftChanged() {
            const page = scene.page, went = page.drift - scene.ran, off = page.pos - scene.time;
            scene.ran = page.drift;
            scene.time = Math.abs(off) > 0.4 ? page.pos : scene.time + went + (off - went) * 0.12;
            // On the way to or from here FolioCross has it drawn.
            if (!scene.travel)
                scene.draw();
        }
        function onPosChanged() {
            const page = scene.page;
            if (page.cameraStrength <= 0 || Math.abs(page.pos - scene.time) > 0.4) {
                scene.time = page.pos;
                scene.draw();
            }
        }
    }
    onVisibleChanged: if (scene.visible) scene.time = scene.page.pos
    onSetChanged: Qt.callLater(scene.draw)
    onTravelChanged: if (!scene.travel) scene.draw()
    Component.onCompleted: scene.draw()
    function settle(): void { scene.draw(); }

    // The order they were last in, from the back to the front.
    property string order: ""
    property string shown: ""
    property bool rest: false
    function draw(): void {
        const things_ = scene.set.things, count = things_.length;
        if (count === 0 || things.count !== count)
            return;
        // Still, everything is where it ends up.
        const now = Appearance.animationsEnabled ? scene.time - scene.start : scene.cast.end, page = scene.page;
        const state = scene.play.frame(scene.cast, scene.set, now, page.drift), look = state.look;
        const vigour = Math.min(1.2, 0.4 + 0.6 * page.moveStrength), far = Math.max(scene.width, scene.height) * 1.1;
        let stance = Folio.times(Folio.scaled((look.zoom ?? 1) * (1 + 0.03 * page.pulse)), Folio.turnedZ((look.roll ?? 0) * vigour));
        stance = Folio.times(Folio.times(stance, Folio.turnedX(look.pitch ?? 0)), Folio.times(Folio.turnedY((look.yaw ?? 0) * vigour), Folio.moved(-(look.x ?? 0), -(look.y ?? 0), -(look.z ?? 0))));
        if (scene.travel)
            stance = Folio.times(scene.travel, stance);
        const lens = Folio.lens(far, scene.width / 2, scene.height / 2);
        const part = scene.parting > 0 ? Cross.parts[scene.kind] : null, row = [];
        // Half the page and a bit, for what the camera shows beyond it.
        const halfW = scene.width * 0.56 / far, halfH = scene.height * 0.56 / far;
        let shown = "";
        for (let i = 0; i < count; i++) {
            const it = things_[i], pose = state.poses[i], thing = things.itemAt(i);
            // Still being made.
            if (!thing || thing.faces.length === 0)
                continue;
            if (!pose) {
                thing.visible = false;
                continue;
            }
            let m = pose.m, a = pose.a ?? 1;
            const off = part ? part(it, i, scene.parting, scene.cast, scene.set) : null;
            if (off) {
                if (off.w)
                    m = Folio.times(off.w, m);
                if (off.l)
                    m = Folio.times(m, off.l);
                a *= off.a ?? 1;
            }
            // Where it is before the viewer, who stands at 0, 0, far.
            const e = Folio.times(stance, m), near = e[11] / far;
            // Gone at once where it would be in the face, not see-through on the way there.
            a *= Math.max(0, Math.min(1, (0.74 - near) * 16));
            // Off the page there is nothing to place.
            const flat = it.kind === "word", w = (flat ? thing.faces[0].width : it.w) / 2, h = (flat ? thing.faces[0].height : it.h) / 2, d = (it.d ?? 0) / 2;
            const x = Math.abs(e[0]) * w + Math.abs(e[1]) * h + Math.abs(e[2]) * d, y = Math.abs(e[4]) * w + Math.abs(e[5]) * h + Math.abs(e[6]) * d, z = Math.abs(e[8]) * w + Math.abs(e[9]) * h + Math.abs(e[10]) * d;
            const deep = far - e[11] + z;
            // Written so that what is no number is left out as well: Qt falls over one.
            if (!(a >= 0.004 && !(pose.fog > 0.97) && Math.abs(e[3]) - x <= halfW * deep && Math.abs(e[7]) - y <= halfH * deep)) {
                thing.visible = false;
                continue;
            }
            thing.visible = true;
            thing.opacity = a;
            const at = Folio.times(lens, e);
            for (const face of thing.faces)
                face.put(at, pose, now);
            shown += i + ",";
            row.push({ i: i, e: e, key: near * 2000 + (it.over ?? 0) - (it.under ? 90000 - (it.lift ?? 0) * 5000 : 0), under: it.under === true, w: w, h: h, d: d, x: x, y: y, z: z });
        }
        // Every other time will do, as long as nothing has come or gone.
        scene.rest = !scene.rest && shown === scene.shown;
        if (scene.rest)
            return;
        scene.shown = shown;
        // Told only when it is another order: moving items about costs a lot.
        const sorted = Folio.fromBehind(row, far), order = sorted.map(one => one.i).join();
        if (order !== scene.order) {
            scene.order = order;
            for (let k = 0; k < sorted.length; k++)
                things.itemAt(sorted[k].i).z = k;
        }
    }

    Repeater {
        id: things
        onItemAdded: Qt.callLater(scene.draw)
        model: scene.set.things

        Item {
            id: thing
            required property var modelData
            // Of a box only those that can be seen at once: one of two to the side, one
            // of two above, and the front, which is also the back.
            property var faces: []
            visible: false
            Component.onCompleted: {
                const it = thing.modelData, make = side => faceComponent.createObject(thing, { it: it, side: side });
                thing.faces = (it.kind !== "box" ? ["flat"] : it.others ? ["front", "top", "back", "bottom", "flank"] : ["front", "flank", "cap"]).map(make);
            }
        }
    }
    Component { id: faceComponent; Face {} }
    component Face: Rectangle {
        id: face
        required property var it
        required property string side
        // Which word is here, if any: on the front of a box, or all round it.
        readonly property int word: face.it.word === undefined ? -1
            : ["flat", "front"].includes(face.side) ? ((face.it.on ?? "front") === "front" ? face.it.word : -1)
            : face.side === "cap" ? (face.it.on === "top" ? face.it.word : -1)
            : face.it.others ? face.it.others[["top", "back", "bottom"].indexOf(face.side)] ?? -1 : -1
        readonly property bool bare: face.it.kind === "word"
        property real ink: face.it.ink ?? 1
        // Light from the front and above.
        property real lit: 1
        // How far it has gone into the paper with the distance; it hides what is behind it
        // all the same.
        property real fog: 0
        readonly property color fill: ColorUtils.mix(scene.ink, scene.paper, (face.ink * face.lit + (face.ink < 0.3 ? (1 - face.lit) * 0.5 : 0)) * (1 - face.fog))
        property var text: null

        width: Math.max(1, face.bare ? face.text?.implicitWidth ?? 1 : face.side === "flank" ? face.it.d : face.it.w)
        height: Math.max(1, face.bare ? face.text?.implicitHeight ?? 1 : ["top", "bottom", "cap"].includes(face.side) ? face.it.d : face.it.h)
        antialiasing: true
        radius: face.it.kind === "disc" ? Math.min(width, height) / 2 : face.side !== "flat" ? 0 : Math.min(width, height) * (face.it.radius ?? 0)
        color: face.bare || face.it.line ? "transparent" : face.fill
        border.width: face.bare ? 0 : face.it.line ? Math.max(1.5, face.it.w * face.it.line) : face.it.edge ? 1.5 : 0
        border.color: face.it.edge ? ColorUtils.mix(scene.ink, scene.paper, 1 - face.fog) : face.fill
        transform: Matrix4x4 { id: turn }

        Component.onCompleted: {
            const drawn = ["flat", "front"].includes(face.side) ? face.it.marks : ["cap", "top"].includes(face.side) ? face.it.tops
                : face.side === "flank" ? face.it.flanks : undefined;
            if (drawn && (!scene.page.light || face.it.needed))
                marksComponent.createObject(face, { of: face, list: drawn });
            if (face.word >= 0) {
                const holder = face.it.half !== undefined ? halfComponent.createObject(face) : face;
                face.text = textComponent.createObject(holder, { of: face });
            }
            const trim = !["flat", "front"].includes(face.side) ? null : face.it.inner ? innerComponent : face.it.windows ? windowsComponent
                : face.it.stripes ? stripesComponent : face.it.shine ? shineComponent : face.it.spoke ? spokeComponent
                : face.it.holes ? holesComponent : face.it.ticks ? ticksComponent : null;
            trim?.createObject(face, { of: face });
        }

        // `m` is the view times where the thing is. A face is given by the ways its
        // width and height go in the thing, and its middle.
        function put(m: var, pose: var, now: real): void {
            const it = face.it, w = it.d / 2;
            switch (face.side) {
            case "flat": face.lay(m, 1, 0, 1, 0, 0, 0, 0, false, 1); break;
            case "front":
                if (!face.lay(m, 1, 0, 1, 0, 0, 0, w, true, 1) && !it.others)
                    face.lay(m, -1, 0, 1, 0, 0, 0, -w, true, 0.76);
                break;
            case "back": face.lay(m, 1, 0, -1, 0, 0, 0, -w, true, 0.76); break;
            case "top": face.lay(m, 1, 0, 0, 1, 0, -it.h / 2, 0, true, 0.62); break;
            case "bottom": face.lay(m, 1, 0, 0, -1, 0, it.h / 2, 0, true, 0.9); break;
            case "cap":
                if (!face.lay(m, 1, 0, 0, 1, 0, -it.h / 2, 0, true, face.word >= 0 ? 1 : 0.62))
                    face.lay(m, 1, 0, 0, -1, 0, it.h / 2, 0, true, 0.9);
                break;
            case "flank":
                if (!face.lay(m, 0, -1, 1, 0, it.w / 2, 0, 0, true, 0.76))
                    face.lay(m, 0, 1, 1, 0, -it.w / 2, 0, 0, true, 0.76);
            }
            if (pose.ink !== undefined || face.ink !== (it.ink ?? 1))
                face.ink = pose.ink ?? it.ink ?? 1;
            if (face.fog !== (pose.fog ?? 0))
                face.fog = pose.fog ?? 0;
            if (!face.text || !face.visible)
                return;
            // From behind a card is blank.
            face.text.visible = face.bare || face.facing;
            const sung = now >= (scene.cast.t[it.word] ?? 0) - 0.03;
            face.text.opacity = (pose.text ?? 1) * (face.ink > 0.5 ? 1 : 1 - face.fog) * (it.dim && !sung ? it.dim : 1);
        }
        property bool facing: true
        // Its width goes along x by ux and z by uz, its height along y by vy and z by
        // vz, about ox, oy, oz. Whether it is seen; the side of a box isn't always.
        function lay(m: var, ux: real, uz: real, vy: real, vz: real, ox: real, oy: real, oz: real, solid: bool, lit: real): bool {
            const a = m[0] * ux + m[2] * uz, e = m[4] * ux + m[6] * uz, p = m[12] * ux + m[14] * uz;
            const b = m[1] * vy + m[2] * vz, f = m[5] * vy + m[6] * vz, q = m[13] * vy + m[14] * vz;
            const W = face.width / 2, H = face.height / 2;
            const c = m[0] * ox + m[1] * oy + m[2] * oz + m[3] - a * W - b * H, g = m[4] * ox + m[5] * oy + m[6] * oz + m[7] - e * W - f * H, r = m[12] * ox + m[13] * oy + m[14] * oz + m[15] - p * W - q * H;
            // Which way round it comes out on the page.
            const seen = a * (f * r - g * q) - b * (e * r - g * p) + c * (e * q - f * p) > 0;
            if (solid) {
                face.visible = seen;
                if (!seen)
                    return false;
                if (face.lit !== lit)
                    face.lit = lit;
            }
            face.facing = seen && (!solid || face.it.others !== undefined || oz >= 0);
            // The plane is flat, so its own depth is left alone; see FolioPlane.
            turn.matrix = Qt.matrix4x4(a, b, 0, c, e, f, 0, g, 0, 0, 1, 0, p, q, 0, r);
            return true;
        }
    }

    Component {
        id: textComponent
        FolioText {
            id: text
            required property var of
            readonly property var it: of.it
            readonly property var cue: scene.cues[of.word] ?? null
            page: scene.page
            face: scene.face
            // The words passing by on the other sides of a box have to fit it too.
            size: text.it.others && of.word !== text.it.word ? Math.min(text.it.size, (text.it.w - text.it.size * 0.3) / Math.max(0.6, scene.cast.em[of.word] ?? 1)) : text.it.size ?? 1
            horizontalAlignment: Text.AlignHCenter
            lineHeight: 0.9
            // Only a word by itself can act; a few together have but the accent.
            sungWord: (cue?.hold !== undefined || cue?.feel) && of.word === text.it.word ? cue : null
            text: scene.page.shape(scene.face, text.cue?.text ?? "")
            x: of.bare ? 0 : (parent.width - width) / 2 - (text.it.half ?? 0) * parent.width / 2 + (text.it.aside ?? 0)
            y: of.bare ? 0 : (parent.height - height) / 2 + (text.it.low ?? 0)
            readonly property color plain: of.bare ? (text.it.tone === 0 ? scene.paper : scene.ink) : of.ink > 0.5 ? scene.paper : scene.ink
            tone: text.cue?.key && !text.sungWord ? scene.page.accentFor(text.plain) : text.plain
        }
    }
    // Half a word for each of a pair of doors.
    Component { id: halfComponent; Item { anchors.fill: parent; clip: true } }
    // A road sign's inner line, a balloon's shine, a wheel's spoke.
    Component {
        id: innerComponent
        Rectangle {
            required property var of
            anchors.fill: parent
            anchors.margins: of.height * 0.05
            radius: of.height * 0.07
            color: "transparent"
            border.width: Math.max(1.5, of.height * 0.014)
            border.color: of.ink > 0.5 ? scene.paper : scene.ink
            // Fainter where it is only a crate or a car.
            opacity: of.side === "front" || of.it.half !== undefined || of.word < 0 ? 0.45 : 1
        }
    }
    // What is drawn on a face; stage.js says how.
    Component {
        id: marksComponent
        Item {
            id: marks
            required property var of
            required property var list
            anchors.fill: parent
            opacity: 1 - of.fog
            Repeater {
                model: marks.list.length
                Rectangle {
                    required property int index
                    readonly property var it: marks.list[index]
                    width: it[2] < 0 ? -it[2] * marks.width : it[2] * marks.height
                    height: it[3] * marks.height
                    x: it[0] * marks.width - width / 2
                    y: it[1] * marks.height - height / 2
                    radius: Math.min(width, height) / 2 * (it[5] ?? 0)
                    rotation: it[6] ?? 0
                    antialiasing: true
                    color: it[4] >= 2 ? ColorUtils.mix(scene.ink, scene.paper, it[4] - 2) : Qt.alpha(it[4] < 0 ? scene.paper : scene.ink, Math.abs(it[4]))
                }
            }
        }
    }
    // The windows of a house, some with a light on.
    Component {
        id: windowsComponent
        Item {
            id: panes
            required property var of
            readonly property int across: of.it.windows[0]
            readonly property int down: of.it.windows[1]
            anchors.fill: parent
            anchors.topMargin: of.height * of.it.below
            Repeater {
                model: Math.min(40, panes.across * panes.down)
                Rectangle {
                    required property int index
                    readonly property real cellW: panes.width * 0.88 / panes.across
                    readonly property real cellH: panes.height * 0.94 / panes.down
                    x: panes.width * 0.06 + (index % panes.across + 0.24) * cellW
                    y: (Math.floor(index / panes.across) + 0.2) * cellH
                    width: cellW * 0.52
                    height: cellH * 0.56
                    color: panes.of.ink > 0.5 ? scene.paper : scene.ink
                    opacity: Folio.noise(index + panes.of.it.w, 61) < 0.4 ? 0.85 : 0.22
                }
            }
        }
    }
    Component {
        id: stripesComponent
        Item {
            id: stripes
            required property var of
            anchors.fill: parent
            clip: true
            Repeater {
                model: stripes.of.it.stripes
                Rectangle {
                    required property int index
                    readonly property real step: stripes.width / stripes.of.it.stripes
                    x: (index + 0.25) * step
                    y: -stripes.height
                    width: step * 0.42
                    height: stripes.height * 3
                    rotation: 32
                    antialiasing: true
                    color: scene.paper
                    opacity: 0.6
                }
            }
        }
    }
    Component {
        id: shineComponent
        Rectangle {
            required property var of
            x: of.width * 0.24; y: of.height * 0.15
            width: of.width * 0.13; height: of.height * 0.24
            radius: width / 2
            rotation: 28
            color: Qt.alpha(of.ink > 0.5 ? scene.paper : scene.ink, 0.35)
        }
    }
    // The holes down both sides of a film, and the marks on a rule.
    Component {
        id: holesComponent
        Item {
            id: holes
            required property var of
            anchors.fill: parent
            Repeater {
                model: 14
                Rectangle {
                    required property int index
                    width: holes.height * 0.07
                    height: holes.height * 0.085
                    radius: width * 0.25
                    x: index < 7 ? holes.width * 0.022 : holes.width * 0.978 - width
                    y: ((index % 7) + 0.5) / 7 * holes.height - height / 2
                    color: ColorUtils.mix(scene.ink, scene.paper, 0.12)
                }
            }
        }
    }
    Component {
        id: ticksComponent
        Item {
            id: ticks
            required property var of
            anchors.fill: parent
            Repeater {
                model: Math.min(26, Math.floor(ticks.width / Math.max(1, ticks.height) * 6))
                Rectangle {
                    required property int index
                    x: ticks.height * (0.3 + index / 6 * (1 - 0.6 * ticks.height / ticks.width))
                    width: Math.max(1.5, ticks.height * 0.014)
                    height: ticks.height * (index % 5 ? 0.08 : 0.15)
                    color: ticks.of.ink > 0.5 ? scene.paper : scene.ink
                    opacity: 0.6
                }
            }
        }
    }
    Component {
        id: spokeComponent
        Rectangle {
            required property var of
            anchors.centerIn: parent
            width: of.width * 0.72; height: of.height * 0.12
            color: scene.paper
        }
    }
}
