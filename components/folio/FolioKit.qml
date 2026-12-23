pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio
import "kit.js" as Kit

// Plays the scenes with depth in kit.js: words, rows or phrases as planes in a
// space, each standing where its recipe's pose puts it.
FolioScene {
    id: scene
    required property string kind
    spatial: true
    function settle(): void { room.settle(); }
    readonly property var recipe: Kit.space[kind]
    readonly property var act: Kit.acts[kind] ?? ({})
    // The word being sung, gone over to smoothly.
    property real now: Math.max(0, sung - 1)
    Behavior on now { enabled: scene.lively; SpringAnimation { spring: 3; damping: 0.42; epsilon: 0.005 } }
    readonly property real vigour: Math.min(1.25, page.moveStrength) * (1 - 0.45 * quick)
    readonly property string face: recipe.face
    readonly property bool phrases: recipe.unit === "piece"
    readonly property bool rtl: Folio.isRtl(words)
    readonly property bool boxed: recipe.plate === "solid" || recipe.plate === "line"
    readonly property var set: Kit.sets[recipe.set ?? "stack"]
    readonly property bool firm: recipe.firm ?? false
    // The knocks a solid body takes, and its going, are the whole body's.
    readonly property bool body: recipe.body ?? false
    property var whole: null
    property real solidity: 1
    function carryBody(): void {
        const back = -(recipe.pose === "cube" ? measure.wide : measure.tall) / 2, hit = act.hit ?? {}, felt = knock.felt(sung - 1), s = measure.size;
        let m = Folio.times(Folio.moved(0, 0, back + ((hit.z ?? 0) * felt - 5 * leaveT) * s), Folio.turnedX((hit.rx ?? 0) * felt));
        scene.whole = Folio.times(Folio.times(m, Folio.turnedY((hit.ry ?? 0) * felt)), Folio.moved(0, 0, -back));
        const near = room.nearness(scene.whole[3], scene.whole[7], scene.whole[11]);
        scene.solidity = (1 - leaveT) * Math.max(0, Math.min(1, (0.78 - near) * 16));
    }
    // Round what is on a card, in type sizes.
    readonly property real pad: recipe.plate === "line" ? 0.5 : boxed ? (phrases ? 0.42 : 0.16) : 0
    // Too fast to come in word by word: all of it stands there from the start.
    readonly property bool steady: quick > 0.3 && !phrases
    leaveDuration: 380

    layout: phrases ? null : Folio.fit(
        words.map(word => page.room(face, word) + 2 * pad),
        width * page.fill * set.wide * (recipe.pose === "flat" ? 0.86 : 0.82), height * page.fill * set.tall * 0.78,
        { gap: boxed ? 0.14 : recipe.gap ?? 0.27, lead: boxed ? 1.42 : recipe.lead ?? 1.1, center: set.center, rtl: rtl,
          weights: set.grand ? Folio.emphasis(words) : undefined, maxSize: height * 0.32 * page.textScale })

    // { w, h, x, y, size, first, last, spots, row, nth, u, v, along }: x, y from the middle.
    readonly property var pieces: scene.phrases ? scene.phrased() : scene.blocked()
    function phrased(): var {
        const ems = words.map(word => page.room(face, word));
        const out = Folio.spells(words, ems, 1.1, 8).map(part => {
            const fit = Folio.fit(ems.slice(part.first, part.last + 1), width * page.fill * (boxed ? 0.6 : 0.7), height * (boxed ? 0.4 : 0.48),
                { gap: 0.31, lead: 1.06, center: true, rtl: rtl, maxSize: height * 0.3 * page.textScale });
            const edge = fit.size * pad;
            return { w: fit.width + 2 * edge, h: fit.height + (boxed ? 1.2 * edge : 0), size: fit.size, first: part.first, last: part.last, words: words.slice(part.first, part.last + 1),
                     spots: fit.words.map(spot => Object.assign({}, spot, { x: spot.x + edge, y: spot.y + (boxed ? 0.6 * edge : 0) })), row: 0, nth: 0, u: 0, v: 0, x: 0, y: 0 };
        });
        // Faces of one body are all as big.
        if (["cube", "prism"].includes(recipe.pose)) {
            const wide = Math.max(1, ...out.map(part => part.w)), tall = Math.max(1, ...out.map(part => part.h));
            for (const part of out) {
                part.spots = part.spots.map(spot => Object.assign({}, spot, { x: spot.x + (wide - part.w) / 2, y: spot.y + (tall - part.h) / 2 }));
                part.w = wide;
                part.h = tall;
            }
        }
        let along = 0;
        for (let i = 0; i < out.length; i++) {
            if (i > 0)
                along += (out[i - 1].w + out[i].w) / 2 + width * 0.09;
            out[i].along = rtl ? -along : along;
        }
        return out;
    }
    function blocked(): var {
        const spots = layout.words, out = [];
        const edge = layout.size * pad;
        function piece(first, last) {
            const some = spots.slice(first, last + 1);
            const left = Math.min(...some.map(spot => spot.x)), right = Math.max(...some.map(spot => spot.x + spot.w));
            const top = Math.min(...some.map(spot => spot.y)), foot = Math.max(...some.map(spot => spot.y + spot.h));
            const x = (left + right - layout.width) / 2, y = (top + foot - layout.height) / 2;
            out.push({ w: right - left, h: foot - top - (boxed ? layout.size * 0.16 : 0), size: layout.size, first: first, last: last, words: words.slice(first, last + 1),
                       spots: some.map(spot => ({ x: spot.x - left + edge, y: spot.y - top - (boxed ? layout.size * 0.08 : 0), w: spot.w, h: spot.h, size: spot.size })),
                       row: spots[first].row, nth: first - spots.findIndex(spot => spot.row === spots[first].row),
                       x: x, y: y, u: 2 * x / Math.max(1, layout.width), v: 2 * y / Math.max(1, layout.height), along: x });
        }
        for (let i = 0; i < spots.length; i++) {
            let last = i;
            while (recipe.byRow && last + 1 < spots.length && spots[last + 1].row === spots[i].row)
                last++;
            piece(i, last);
            i = last;
        }
        return out;
    }
    readonly property var measure: ({
        n: pieces.length, W: width, H: height, size: pieces[0]?.size ?? 1,
        rows: phrases ? 1 : (layout.words[layout.words.length - 1]?.row ?? 0) + 1,
        wide: Math.max(1, ...pieces.map(piece => piece.w)), tall: Math.max(1, ...pieces.map(piece => piece.h))
    })
    readonly property var stands: pieces.map((piece, i) => Object.assign({ x: 0, y: 0, z: 0, rx: 0, ry: 0, rz: 0 },
        Kit.poses[recipe.pose](measure, piece, i)))

    // The piece being sung.
    readonly property int at: {
        let found = 0;
        for (let i = 1; i < pieces.length; i++) {
            if (pieces[i].first < sung)
                found = i;
        }
        return found;
    }
    readonly property var stand: scene.stands[scene.at] ?? ({ x: 0, y: 0, z: 0, rx: 0, ry: 0, rz: 0 })
    function gaze(): var {
        const spot = scene.phrases ? null : scene.pieces[scene.at];
        return { x: scene.width / 2 + (spot?.x ?? 0), y: scene.height / 2 + (spot?.y ?? 0) };
    }

    component Glide: SpringAnimation {
        spring: scene.recipe.spring?.[0] ?? 3
        damping: scene.phrases ? (scene.recipe.spring?.[1] ?? 0.34) : 0.4
        epsilon: 0.002
    }
    readonly property bool lively: Appearance.animationsEnabled

    FolioKnock { id: knock; scene: scene }

    FolioSpace {
        id: room
        readonly property var way: Kit.along(scene.act.path, (scene.page.take + 1) / 2)
        readonly property real track: scene.phrases ? 0 : (scene.act.track ?? 0.2) * (1 - 0.4 * scene.quick)
        readonly property var word: scene.phrases ? null : scene.stands[scene.at]
        readonly property var look: scene.recipe.view ?? ({})
        readonly property real follow: scene.phrases ? scene.recipe.follow ?? 1 : 0
        readonly property real seed: scene.lineIndex * 1.7
        readonly property real sway: (look.sway ?? 0) * Math.min(1.4, scene.page.moveStrength) * (1 - 0.6 * scene.quick)
        readonly property int side: look.yaw && scene.lineIndex % 2 ? -1 : 1
        // Where the view is going, and where it has got to.
        property real toX: scene.phrases ? scene.stand.x : (word?.x ?? 0) * track
        property real toY: scene.phrases ? scene.stand.y : (word?.y ?? 0) * track
        property real toZ: scene.phrases ? scene.stand.z : 0
        property real toYaw: -scene.stand.ry * follow - (scene.phrases ? 0 : (look.lean ?? 0) * 13 * (scene.pieces[scene.at]?.u ?? 0))
        property real toPitch: -scene.stand.rx * follow + (scene.phrases ? 0 : (look.lean ?? 0) * 9 * (scene.pieces[scene.at]?.v ?? 0))
        property real toRoll: -scene.stand.rz * follow
        Behavior on toX { enabled: scene.lively; Glide { epsilon: 0.2 } }
        Behavior on toY { enabled: scene.lively; Glide { epsilon: 0.2 } }
        Behavior on toZ { enabled: scene.lively; Glide { epsilon: 0.2 } }
        Behavior on toYaw { enabled: scene.lively; Glide { epsilon: 0.02 } }
        Behavior on toPitch { enabled: scene.lively; Glide { epsilon: 0.02 } }
        Behavior on toRoll { enabled: scene.lively; Glide { epsilon: 0.02 } }
        aimX: toX
        aimY: toY
        aimZ: toZ
        yaw: toYaw + (look.yaw ?? 0) * side + sway * Math.sin(scene.page.drift * 0.7 + seed)
            + (look.orbit ?? 0) * scene.page.take * Math.min(1, scene.page.moveStrength) * (1 - 0.6 * scene.quick)
            + way[0] * side * scene.vigour
        pitch: toPitch + (look.pitch ?? 0) + sway * 0.4 * Math.cos(scene.page.drift * 0.53 + seed) + way[1] * scene.vigour
        roll: toRoll + ((look.roll ?? 0) + way[2] * scene.vigour) * side
        zoom: (1 + (way[3] - 1) * scene.vigour) * (1 + 0.03 * scene.page.pulse)
        travel: scene.travel
        held: scene.page.light && scene.page.ticks

        // The solid itself: four sides and two ends, each lit by how it faces.
        Repeater {
            id: sides_
            model: scene.body ? 6 : 0
            Rectangle {
                id: side
                required property int index
                readonly property bool upright: scene.recipe.pose === "cube"
                readonly property real deep: upright ? scene.measure.wide : scene.measure.tall
                readonly property bool end: index > 3
                // A little over, so that no light comes through at the edges.
                width: (end && !upright ? deep : scene.measure.wide) + 1.5
                height: (end && upright ? deep : scene.measure.tall) + 1.5
                z: -9
                visible: false
                antialiasing: true
                property real lit: 1
                color: ColorUtils.mix(scene.ink, scene.paper, lit)
                transform: Matrix4x4 { id: turn_ }
                function refresh(): void {
                    const way = side.index % 2 ? -1 : 1;
                    let m;
                    if (!side.end) {
                        const at = Kit.poses[scene.recipe.pose](scene.measure, null, side.index);
                        m = Folio.times(Folio.moved(at.x ?? 0, at.y ?? 0, at.z), Folio.times(Folio.turnedY(at.ry ?? 0), Folio.turnedX(at.rx ?? 0)));
                    } else {
                        m = side.upright ? Folio.times(Folio.moved(0, -way * scene.measure.tall / 2, -side.deep / 2), Folio.turnedX(way * 90))
                            : Folio.times(Folio.moved(way * scene.measure.wide / 2, 0, -side.deep / 2), Folio.turnedY(way * 90));
                    }
                    m = Folio.times(scene.whole, m);
                    side.visible = scene.solidity > 0.004 && room.faces(m);
                    if (!side.visible)
                        return;
                    const all = Folio.times(room.stance, m), size = Math.hypot(all[2], all[6], all[10]) || 1;
                    side.lit = Math.round((0.6 + 0.4 * Math.max(0, all[10] / size)) * 40) / 40;
                    side.opacity = scene.solidity;
                    const v = Folio.times(room.view, m), x = -side.width / 2, y = -side.height / 2;
                    turn_.matrix = Qt.matrix4x4(v[0], v[1], 0, v[0] * x + v[1] * y + v[3], v[4], v[5], 0, v[4] * x + v[5] * y + v[7], 0, 0, 1, 0, v[12], v[13], 0, v[12] * x + v[13] * y + v[15]);
                }
            }
        }
        Repeater {
            id: pieces_
            model: scene.pieces

            Item {
                id: one
                required property var modelData
                required property int index
                readonly property var stand: scene.stands[index] ?? scene.stand
                readonly property bool come: scene.steady || scene.sung > modelData.first
                readonly property int apart: index - scene.at
                property real t: come ? 1 : 0
                Behavior on t {
                    enabled: scene.lively
                    SpringAnimation { spring: scene.recipe.spring?.[0] ?? 3; damping: scene.recipe.spring?.[1] ?? 0.27; epsilon: 0.001 }
                }
                // What is left of it before and after its turn.
                property real share: !scene.phrases || apart === 0 ? 1 : apart < 0 ? (apart > -3 ? scene.recipe.past ?? 0 : 0)
                    : apart === 1 ? scene.recipe.next ?? 0 : 0
                Behavior on share {
                    enabled: scene.lively && !scene.body
                    NumberAnimation { duration: one.apart === 0 ? scene.recipe.slow ?? 260 : scene.recipe.fade ?? 260; easing.type: scene.recipe.slow && one.apart === 0 ? Easing.InQuad : Easing.OutQuad }
                }
                // Its back is to the viewer: a blank card.
                property bool away: false
                // How far a thick one has gone into the paper; faded, its body would show.
                property real fog: 0
                // A pushed-off card.
                property real off: scene.phrases && apart < 0 && scene.recipe.out ? 1 : 0
                Behavior on off { enabled: scene.lively; NumberAnimation { duration: 340; easing.type: Easing.InOutQuad } }
                function way(n: int): real { return scene.recipe.scatter ? 2 * Kit.noise(one.index + scene.lineIndex * 7, 40 + n) - 1 : 1; }
                onTChanged: room.touch()
                onShareChanged: room.touch()
                onOffChanged: room.touch()
                onStandChanged: room.touch()
                Component.onCompleted: room.touch()

                anchors.fill: parent
                z: scene.phrases ? -Math.abs(apart) : stand.z / 100
                visible: false

                // Where it is by now, all in one go: see FolioSpace.settle().
                function refresh(): void {
                    const recipe = scene.recipe, act = scene.act, piece = one.modelData, stand = one.stand, t = one.t, off = one.off;
                    const drift = scene.page.drift, quick = scene.quick, phrases = scene.phrases, vigour = scene.vigour, on = Math.min(1, t);
                    // Leaving, one after the other.
                    const gone = scene.body ? 0 : scene.leaveT <= 0 ? 0 : Math.max(0, Math.min(1, scene.leaveT * 1.5 - 0.5 * one.index / Math.max(1, scene.pieces.length)));
                    const k = (1 - t) * (phrases ? 1 : 1 - quick), going = Math.max(gone, off);
                    let a = one.share * (phrases && !recipe.from ? 1 : Math.max(0, Math.min(1, t * 2.4))) * (1 - gone) * (1 - off);
                    if (scene.body)
                        a = one.share * scene.solidity;
                    else if (scene.firm)
                        a = t > 0.004 && (one.apart <= 0 || !phrases) && off < 0.996 ? 1 - gone : 0;
                    if (!(a > 0.004)) {
                        one.visible = false;
                        return;
                    }
                    const f = recipe.from ?? {}, o = recipe.out ?? act.out ?? { z: -5 }, hit = scene.body ? {} : act.hit ?? {}, idle = recipe.idle, s = piece.size;
                    // The blow of the words sung, and how far this one is from the last.
                    const felt = knock.felt(phrases ? (one.apart === 0 ? scene.sung - 1 : -9) : piece.first);
                    const back = (act.focus ?? 0) * Math.min(4, Math.abs(piece.first - scene.now)) * vigour * on;
                    // The surface folding and opening.
                    const fold = act.flex ? 1 + act.flex * Math.sin(drift * 1.7 + scene.lineIndex) * vigour : 1;
                    const rock = idle ? Math.sin(drift * 1.5 + one.index * 1.3) * Math.min(1.3, scene.page.moveStrength) * (1 - quick) * on : 0;

                    const x = (f.x ?? 0) * s * k * way(1) + (o.x ?? 0) * s * going;
                    const y = (f.y ?? 0) * s * k * way(2) + (o.y ?? 0) * s * going + (idle?.y ?? 0) * s * rock + (hit.y ?? 0) * s * felt;
                    const z = (f.z ?? 0) * s * k * way(3) + (o.z ?? 0) * s * going + ((hit.z ?? 0) * felt - back) * s;
                    let m = Folio.moved(stand.x, stand.y + y, stand.z * fold);
                    if (stand.ry)
                        m = Folio.times(m, Folio.turnedY(stand.ry * fold));
                    if (stand.rx)
                        m = Folio.times(m, Folio.turnedX(stand.rx * fold));
                    if (stand.rz)
                        m = Folio.times(m, Folio.turnedZ(stand.rz));
                    if (x || z)
                        m = Folio.times(m, Folio.moved(x, 0, z));
                    const px = (f.px ?? 0) * piece.w / 2, py = (f.py ?? 0) * piece.h / 2;
                    const rx = (f.rx ?? 0) * k * way(4) + (idle?.rx ?? 0) * rock + (o.rx ?? 0) * going + (hit.rx ?? 0) * felt, ry = (f.ry ?? 0) * k * way(5) + (idle?.ry ?? 0) * rock + (o.ry ?? 0) * going + (hit.ry ?? 0) * felt, rz = (f.rz ?? 0) * k * way(6) + (o.rz ?? 0) * going + (idle?.rz ?? 0) * rock + (hit.rz ?? 0) * felt;
                    if (rx || ry || rz) {
                        if (px || py)
                            m = Folio.times(m, Folio.moved(px, py, 0));
                        if (rz)
                            m = Folio.times(m, Folio.turnedZ(rz));
                        if (ry)
                            m = Folio.times(m, Folio.turnedY(ry));
                        if (rx)
                            m = Folio.times(m, Folio.turnedX(rx));
                        if (px || py)
                            m = Folio.times(m, Folio.moved(-px, -py, 0));
                    }
                    const swell = (f.s !== undefined && k !== 0 ? Math.max(0.01, 1 - (1 - f.s) * k) : 1) * Math.max(0.01, (1 + (hit.s ?? 0) * felt) * (o.s === undefined ? 1 : 1 - (1 - o.s) * going));
                    if (swell !== 1)
                        m = Folio.times(m, Folio.scaled(swell));

                    // Solid bodies hide their far sides; nothing comes too near the eye.
                    if (scene.body)
                        m = Folio.times(scene.whole, m);
                    const nearness = scene.body ? 0 : phrases || k > 0.01 || going > 0 ? room.nearness(m[3], m[7], m[11]) : 0;
                    a *= Math.max(0, Math.min(1, (0.78 - nearness) * 6));
                    if (!(a > 0.004) || (phrases && !room.faces(m))) {
                        one.visible = false;
                        return;
                    }
                    one.visible = true;
                    one.fog = recipe.thick ? 1 - a : 0;
                    one.opacity = recipe.thick ? 1 : a;
                    if (scene.firm && !phrases)
                        one.away = !room.faces(m);
                    const at = Folio.times(room.view, m);
                    front.lay(at, 0);
                    for (let i = 0; i < body.count; i++)
                        body.itemAt(i)?.lay(at, -(body.count - i) * s * 0.3 / body.count);
                }

                // From the back to the front: the body, then the face.
                Repeater {
                    id: body
                    model: scene.recipe.thick ?? 0
                    Face {
                        required property int index
                        piece: one
                        body: 0.34 + 0.2 * index / (scene?.recipe.thick ?? 1)
                    }
                }
                Face { id: front; piece: one; front: true }
            }
        }
        onSettled: {
            if (scene.body) {
                scene.carryBody();
                for (let i = 0; i < sides_.count; i++)
                    sides_.itemAt(i)?.refresh();
            }
            for (let i = 0; i < pieces_.count; i++)
                pieces_.itemAt(i)?.refresh();
        }
    }
    onLeaveTChanged: room.touch()
    onNowChanged: room.touch()
    Connections {
        target: knock
        function onFirstChanged() { room.touch(); }
        function onSecondChanged() { room.touch(); }
    }
    Connections {
        target: scene.page
        enabled: scene.visible
        function onDriftChanged() {
            room.touch();
            if (room.held && !scene.travel)
                room.settle();
        }
    }

    component Face: Item {
        id: face
        required property var piece
        // Kept, so that nothing here looks for it while the scene is taken down.
        readonly property var own: piece?.modelData ?? ({ w: 1, h: 1, size: 1, first: 0, spots: [], words: [] })
        property bool front: false
        // How far its ink goes over to the paper.
        property real body: 0
        width: Math.max(1, own.w)
        height: Math.max(1, own.h)
        transform: Matrix4x4 { id: turn }
        // Where its piece is on the page, and how far behind that it lies; its own
        // depth is left alone, see FolioPlane.
        function lay(m: var, z: real): void {
            const x = -face.width / 2, y = -face.height / 2;
            turn.matrix = Qt.matrix4x4(m[0], m[1], 0, m[0] * x + m[1] * y + m[2] * z + m[3], m[4], m[5], 0, m[4] * x + m[5] * y + m[6] * z + m[7],
                0, 0, 1, 0, m[12], m[13], 0, m[12] * x + m[13] * y + m[14] * z + m[15]);
        }

        Item {
            anchors.fill: parent

            Rectangle {
                anchors.fill: parent
                visible: scene.boxed && !scene.body
                radius: face.own.size * 0.14
                antialiasing: true
                // Sides of a body away from the light.
                color: !scene || scene.recipe.plate === "line" ? "transparent"
                    : ColorUtils.mix(scene.ink, scene.paper, scene.phrases && (face.piece?.apart ?? 0) !== 0 ? 0.76 : 1)
                border.width: scene.recipe.plate === "line" ? Math.max(1, face.own.size * 0.035) : 0
                border.color: scene.ink
            }
            Rectangle {
                visible: scene.recipe.plate === "rule"
                y: parent.height - height
                width: parent.width
                height: Math.max(1, face.own.size * 0.035)
                antialiasing: true
                color: scene.ink
            }
            Repeater {
                model: face.own.words
                FolioText {
                    visible: !(face.piece?.away ?? false)
                    required property var modelData
                    required property int index
                    readonly property var spot: face.own.spots[index] ?? ({ x: 0, y: 0, w: 1, h: 1, size: 1 })
                    readonly property bool lit: face.own.first + index < (scene?.sung ?? 0)
                    readonly property color bright: scene.recipe.plate === "solid" ? scene.paper : scene.ink
                    readonly property color other: scene.recipe.plate === "solid" ? scene.ink : scene.paper
                    page: scene.page
                    face: scene.face
                    size: spot.size ?? face.own.size
                    sungWord: face.front ? modelData : null
                    text: scene.page.shape(scene.face, modelData.text)
                    x: spot.x
                    // Of a few words together, the one being sung jumps out.
                    readonly property real felt: !scene?.phrases || (face.piece?.apart ?? 1) !== 0 ? 0 : knock.felt(face.own.first + index)
                    y: spot.y - felt * spot.h * 0.1
                    // No further than the gaps beside it.
                    scale: 1 + felt * Math.min(0.13, 0.16 * size / Math.max(1, width))
                    height: spot.h
                    // All of a piece is there to be read; each word lights up as it is sung.
                    tone: (face.piece?.fog ?? 0) > 0 ? ColorUtils.mix(scene.paper, clear, face.piece.fog) : clear
                    property color clear: face.body > 0 ? ColorUtils.mix(scene.ink, scene.paper, face.body)
                        : lit ? bright : ColorUtils.mix(bright, other, 0.5)
                    Behavior on clear { enabled: scene.lively && face.front; ColorAnimation { duration: 160 } }
                }
            }
        }
    }
}
