pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio
import "kit.js" as Kit

// Plays the scenes in kit.js whose words come letter by letter.
FolioScene {
    id: scene
    required property string kind
    readonly property var recipe: Kit.letters[kind]
    readonly property var act: Kit.acts[kind] ?? ({})
    readonly property var way: Kit.along(act.path, (page.take + 1) / 2)
    readonly property real vigour: Math.min(1.25, page.moveStrength) * (1 - 0.45 * quick)
    readonly property string face: recipe.face
    readonly property string path: recipe.path ?? "flat"
    readonly property var set: Kit.sets[recipe.set ?? "stack"]
    readonly property bool bent: path === "arch" || path === "bowl"
    readonly property bool steady: quick > 0.3
    leaveDuration: 340

    layout: Folio.fit(
        words.map(word => page.em(face, word.text)),
        width * page.fill * set.wide * (bent ? 0.86 : path === "slope" ? 0.84 : 0.9), height * page.fill * set.tall * (bent ? 0.6 : path === "flat" ? 0.86 : 0.7),
        { gap: 0.29, lead: recipe.idle === "hop" ? 1.42 : path === "wave" ? 1.4 : set.center ? 1.14 : 1.2, center: set.center,
          weights: set.grand ? Folio.emphasis(words) : undefined,
          rtl: Folio.isRtl(words), maxSize: height * 0.34 * page.textScale })
    readonly property real round: width * 0.92

    function eased(u: real): real {
        switch (recipe.ease) {
        case "back": { const v = u - 1; return 1 + 2.4 * v * v * v + 1.4 * v * v; }
        case "spring": return u >= 1 ? 1 : 1 - Math.pow(2, -9 * u) * Math.cos(u * 13);
        case "bounce": {
            const v = u;
            if (v < 0.5) return 4 * v * v;
            if (v < 0.8) return 1 - 0.16 * (1 - Math.pow((v - 0.65) / 0.15, 2));
            return 1 - 0.04 * (1 - Math.pow((v - 0.9) / 0.1, 2));
        }
        }
        return 1 - Math.pow(1 - u, 4);
    }
    function turnOf(j: int, n: int, salt: int): real {
        if (n < 2)
            return 0;
        const u = j / (n - 1);
        switch (recipe.order) {
        case "right": return 1 - u;
        case "middle": return Math.abs(2 * u - 1);
        case "edges": return 1 - Math.abs(2 * u - 1);
        case "any": return Kit.noise(j + salt * 5, 51);
        }
        return u;
    }

    FolioKnock { id: knock; scene: scene }
    Component { id: actorComponent; FolioActor {} }

    Item {
        id: block
        width: scene.layout.width
        height: scene.layout.height
        anchors.centerIn: parent
        rotation: scene.path === "slope" ? -7 * (scene.lineIndex % 2 ? -1 : 1)
            : scene.recipe.idle === "seesaw" ? 2.4 * Math.sin(scene.page.drift * 1.1) * Math.min(1.3, scene.page.moveStrength) : 0
        opacity: 1 - scene.leaveT
        scale: 1 + (scene.way[3] - 1) * scene.vigour
        transform: [
            Rotation { origin.x: block.width / 2; origin.y: block.height / 2; angle: scene.way[2] * scene.vigour * (scene.lineIndex % 2 ? -1 : 1) },
            Translate {
                x: scene.way[0] * scene.layout.size * scene.vigour
                y: scene.way[1] * scene.layout.size * scene.vigour - scene.leaveT * scene.layout.size * 0.5
            }
        ]

        Repeater {
            id: words_
            model: scene.words

            Item {
                id: word
                required property var modelData
                required property int index
                readonly property var spot: scene.layout.words[index] ?? scene.nowhere
                readonly property var parts: Folio.letters(scene.page.shape(scene.face, modelData.text))
                // Where each letter begins, in type sizes.
                readonly property var starts: {
                    const out = [];
                    let before = "";
                    for (const part of parts) {
                        out.push(scene.page.em(scene.face, before + part) - scene.page.em(scene.face, part));
                        before += part;
                    }
                    return out;
                }
                readonly property bool lit: scene.sung > index
                readonly property bool come: scene.steady || lit
                property real p: come ? 1 : 0
                Behavior on p {
                    enabled: Appearance.animationsEnabled
                    NumberAnimation { duration: Math.max(260, Math.min(scene.recipe.time, 260 + 1400 * (word.modelData.d ?? 0.4))) * (1 + scene.recipe.spread) }
                }
                // The jump of the word being sung.
                property real jump: lit ? 1 : 0
                Behavior on jump { enabled: Appearance.animationsEnabled && scene.recipe.idle === "hop"; NumberAnimation { duration: 460 } }

                // Kept still while clipping, so nothing is cut off a curve.
                x: spot.x
                y: spot.y - (clip ? spot.h * 0.06 : 0)
                width: spot.w
                height: spot.h * (clip ? 1.12 : 1)
                clip: scene.recipe.clip === true && p < 1 && scene.path === "flat"

                // A word that shows what it means; its letters do the rest by themselves.
                property var actor: null
                readonly property var mood: modelData.feel ? { t: modelData.t, d: modelData.d, feel: modelData.feel, bits: modelData.bits } : null
                onLitChanged: {
                    word.play();
                    scene.touch();
                }
                Component.onCompleted: word.play()
                function play(): void {
                    if (word.lit && word.mood && !word.actor)
                        word.actor = actorComponent.createObject(word, { page: scene.page, sungWord: word.mood });
                }
                opacity: word.actor?.move ? word.actor.move[5] : 1
                transform: Matrix4x4 {
                    matrix: {
                        const move = word.actor?.move;
                        if (!move)
                            return Qt.matrix4x4();
                        const much = word.actor.vigour, size = word.spot.size, w = word.width, h = word.height, room = Math.min(1, 2.6 * size / Math.max(1, w));
                        const sx = 1 + Math.min(move[2] * much, 0.16 * size / Math.max(1, w)), sy = 1 + move[3] * much, r = move[4] * much * room * Math.PI / 180, c = Math.cos(r), s = Math.sin(r);
                        return Qt.matrix4x4(c * sx, -s * sy, 0, w / 2 - c * sx * w / 2 + s * sy * h / 2 + move[0] * much * size,
                                            s * sx, c * sy, 0, h / 2 - s * sx * w / 2 - c * sy * h / 2 + move[1] * much * size, 0, 0, 1, 0, 0, 0, 0, 1);
                    }
                }
                Loader {
                    anchors.fill: parent
                    z: -1
                    active: word.actor?.bits ?? false
                    sourceComponent: FolioFeel { actor: word.actor; kind: word.modelData.feel; size: word.spot.size; tone: word.modelData.key ? scene.page.accentFor(scene.ink) : scene.ink; seed: word.index * 7 }
                }

                // What stays as it is about each letter: where it is from the middle of the
                // block, when its turn is, and which way it comes from.
                readonly property var cells: parts.map((part, j) => {
                    const salt = word.index * 17 + scene.lineIndex;
                    const way = n => scene.recipe.any ? (Kit.noise(j + salt * 3, 60 + n) < 0.5 ? -1 : 1) * (0.5 + 0.5 * Kit.noise(j + salt, 70 + n))
                        : n === 2 && scene.recipe.turns && j % 2 ? -1 : 1;
                    return { x: word.spot.x + (word.starts[j] ?? 0) * word.spot.size - scene.layout.width / 2, y: word.spot.y + word.spot.h / 2 - scene.layout.height / 2,
                             turn: scene.turnOf(j, word.parts.length, salt), x_: way(1), y_: way(2), r_: way(3) };
                })
                onCellsChanged: scene.touch()
                onPChanged: scene.touch()
                onJumpChanged: scene.touch()
                property bool shown: false

                function place(drift: real): void {
                    const p = word.p, recipe = scene.recipe, cells = word.cells, count = letters.count;
                    if (count !== cells.length || (count > 0 && !letters.itemAt(count - 1)))
                        return;
                    if (p <= 0 && !scene.steady) {
                        for (let j = 0; word.shown && j < count; j++)
                            letters.itemAt(j).opacity = 0;
                        word.shown = false;
                        return;
                    }
                    word.shown = true;
                    const from = recipe.from, hit = scene.act.hit ?? {}, live = scene.act.live ?? {}, spread = recipe.spread, path = scene.path, idle = recipe.idle;
                    const size = word.spot.size, tall = word.spot.h, vigour = scene.vigour, still = 1 - scene.quick, r = scene.round, oy = tall * (recipe.foot ? 0.82 : 0.5);
                    const left = scene.layout.width / 2 - word.x, top = scene.layout.height / 2 - word.y - tall / 2;
                    // To be read ahead when it goes fast, and lit as it is sung.
                    const dim = scene.steady && !word.lit ? 0.42 : 0;
                    for (let j = 0; j < count; j++) {
                        const letter = letters.itemAt(j);
                        if (!letter)
                            return;
                        const cell = cells[j], w = letter.width, half = w / 2;
                        const u = Math.max(0, Math.min(1, p * (1 + spread) - spread * cell.turn));
                        const k = u >= 1 ? 0 : (1 - scene.eased(u)) * still;
                        // The blow of the words sung, letter after letter.
                        const felt = p > 0 ? knock.felt(word.index + 0.55 * j / count) : 0;
                        const sway = Math.sin(drift * 2.6 - (word.index * 3 + j) * (live.wave ?? 0)) * vigour * Math.min(1, u);
                        const homeX = cell.x + half, homeY = cell.y;
                        let x = homeX, y = homeY, angle = 0;
                        if (path === "arch") {
                            const a = homeX / (r - homeY);
                            x = (r - homeY) * Math.sin(a);
                            y = r - (r - homeY) * Math.cos(a) - r * 0.02;
                            angle = a * 180 / Math.PI;
                        } else if (path === "bowl") {
                            const a = homeX / (r + homeY);
                            x = (r + homeY) * Math.sin(a);
                            y = (r + homeY) * Math.cos(a) - r + r * 0.02;
                            angle = -a * 180 / Math.PI;
                        } else if (path === "wave") {
                            const at = homeX / Math.max(1, scene.width) * 7 - drift * 1.9;
                            y = homeY + Math.sin(at) * size * 0.27;
                            angle = Math.cos(at) * size * 0.27 * 7 / Math.max(1, scene.width) * 180 / Math.PI;
                        }
                        if (idle === "ripple")
                            y += Math.sin(drift * 2.1 - homeX / size * 0.7) * size * 0.03;
                        else if (idle === "hop" && word.jump > 0 && word.jump < 1)
                            y -= Math.sin(Math.PI * Math.max(0, Math.min(1, word.jump * 1.5 - 0.5 * j / count))) * size * 0.26;
                        else if (idle === "breathe")
                            x += (j - (count - 1) / 2) * size * (0.012 + 0.012 * Math.sin(drift * 0.9) + 0.1 * k);
                        x += left - half + ((from.x ?? 0) * k * cell.x_ + (hit.x ?? 0) * felt + (live.x ?? 0) * sway) * size;
                        y += top + ((from.y ?? 0) * k * cell.y_ + (hit.y ?? 0) * felt + (live.y ?? 0) * sway) * size;
                        const sx = 1 + ((from.sx ?? 1) - 1) * k + (hit.sx ?? hit.s ?? 0) * felt + (live.s ?? 0) * sway;
                        const sy = 1 + ((from.sy ?? 1) - 1) * k + (hit.sy ?? hit.s ?? 0) * felt + (live.sy ?? live.s ?? 0) * sway;
                        angle = (angle + (from.r ?? 0) * k * cell.r_ + (hit.r ?? 0) * felt + (live.r ?? 0) * sway) * Math.PI / 180;
                        // Scaled about its middle or foot, turned about that or its corner, and moved.
                        const ox = recipe.corner ? 0 : half, a = half * (1 - sx) - ox, b = -oy * sy, c = Math.cos(angle), s = Math.sin(angle);
                        letter.turn.matrix = Qt.matrix4x4(c * sx, -s * sy, 0, x + ox + c * a - s * b, s * sx, c * sy, 0, y + oy + s * a + c * b, 0, 0, 1, 0, 0, 0, 0, 1);
                        letter.opacity = dim > 0 ? dim : from.a === undefined ? (p > 0 ? 1 : 0) : Math.min(1, u * 3.2);
                    }
                }

                Repeater {
                    id: letters
                    model: word.parts

                    Text {
                        required property string modelData
                        readonly property alias turn: turn
                        text: modelData
                        font.family: scene.page.family(scene.face)
                        font.weight: scene.page.weight(scene.face)
                        font.variableAxes: scene.page.axes(scene.face)
                        font.pixelSize: Math.max(1, word.spot.size)
                        renderType: Text.CurveRendering
                        textFormat: Text.PlainText
                        verticalAlignment: Text.AlignVCenter
                        height: word.spot.h
                        color: word.modelData.key ? scene.page.accentFor(scene.ink) : scene.ink
                        opacity: 0
                        onWidthChanged: scene.touch()
                        transform: Matrix4x4 { id: turn }
                    }
                }
            }
        }
    }

    // Everything is worked out once for all that has changed in a frame, in one go:
    // bound to it, each letter would be moved several times over.
    property bool stale: false
    property double drawn: 0
    function touch(): void {
        if (scene.stale || !scene.page)
            return;
        scene.stale = true;
        // On a slow computer only at the pace of the page.
        if (!scene.page?.light || !scene.page.ticks)
            Qt.callLater(scene.draw);
    }
    function draw(): void {
        scene.stale = false;
        scene.drawn = Date.now();
        const drift = scene.page.drift;
        for (let i = 0; i < words_.count; i++)
            words_.itemAt(i)?.place(drift);
    }
    Connections {
        target: scene.page
        enabled: scene.visible
        function onDriftChanged() {
            // While something is moving by itself that has it drawn often enough.
            if (scene.page.light || Date.now() - scene.drawn > 10)
                scene.draw();
        }
        function onTicksChanged() { scene.draw(); }
    }
    Connections {
        target: knock
        function onFirstChanged() { scene.touch(); }
        function onSecondChanged() { scene.touch(); }
    }
    onVisibleChanged: scene.touch()
    Component.onCompleted: scene.touch()
}
