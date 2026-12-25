.pragma library

// Folio's shared scenes: 89 of them, played by four engines. A scene here is
// only a recipe of a few numbers and names, so another one costs next to
// nothing; what an engine needs is made when a line begins and gone with it.
//
//   stage    FolioStage    things built and moved in 3D; those are in stage.js
//                         and plays.js
//   space    FolioKit      words and phrases as planes in a room with depth
//   letters  FolioLetters  words letter by letter, along a line or a curve
//   lens     FolioLens     the whole line seen through a moving lens
//
// `pace`, `most` and `least` are as in folio.js.

function noise(a, b) {
    var v = Math.sin((a + 1) * 127.1 + (b + 1) * 311.7) * 43758.5453;
    return v - Math.floor(v);
}

// How a line is set: `wide`, `tall` shares of the page it may take, from the left
// or in the middle, `grand` with its strong words large.
var sets = {
    stack:  { wide: 1, tall: 1, center: true },
    column: { wide: 0.6, tall: 1.12, center: true },
    band:   { wide: 1.1, tall: 0.56, center: true },
    left:   { wide: 0.94, tall: 1, center: false },
    grand:  { wide: 1.02, tall: 1.06, center: true, grand: true }
};

// ── Space ───────────────────────────────────────────────────────────────────
// pose    where the pieces stand; see poses
// unit    "word": the line as one block, a plane a word. "piece": a few words at
//         a time, each piece as big as it goes, and the view goes from one to
//         the next
// face    the type
// from    where a piece comes from, off its place: x, y, z in type sizes, rx, ry,
//         rz in degrees, s size. `px`, `py` is the point it turns about, -1..1
// spring  how lively it lands: [stiffness, damping]
// view    yaw, pitch, roll of the view, `sway` how far it moves about by itself,
//         `lean` how far it turns to the word being sung
// idle    what it goes on doing: turns and moves like `from`, back and forth
// thick   how many slices make the body of the letters
// plate   "solid" sets a piece on a card of ink, "line" in a frame,
//         "rule" on a line
// past    how much is left of a piece that was sung; next, of one to come
// out     how it goes: like `from`
// firm    of card: it comes and goes by moving, nothing is seen through it
// body    the pieces are the sides of one solid thing, which has its other sides too
// slow    how long a piece takes to appear, `fade` to go
var space = {
    // One piece at a time, the view travelling
    carousel:  { unit: "piece", pose: "ring", face: "heavy", past: 0.14, next: 0.1, spring: [3, 0.34], view: { sway: 5, pitch: -5 } },
    panorama:  { unit: "piece", pose: "inside", face: "heavy", past: 0.3, next: 0.12, spring: [2.6, 0.36], view: { sway: 3 } },
    treads:    { unit: "piece", pose: "treads", face: "heavy", past: 0.16, next: 0, follow: 0.86, spring: [2.8, 0.36], view: { sway: 4, yaw: -14 } },
    helix:     { unit: "piece", pose: "helix", face: "serifBold", past: 0.16, next: 0.08, spring: [2.6, 0.34], view: { sway: 5, roll: -3 } },
    cube:      { body: true, unit: "piece", pose: "cube", face: "heavy", plate: "solid", past: 1, next: 1, spring: [3, 0.32], view: { sway: 7, pitch: -20, yaw: 27 } },
    prism:     { body: true, unit: "piece", pose: "prism", face: "heavy", plate: "solid", past: 1, next: 1, spring: [3, 0.32], view: { sway: 6, yaw: -16, pitch: -27 } },
    deck:      { firm: true, unit: "piece", pose: "deck", face: "serifBold", plate: "solid", past: 0, next: 0, from: { y: 7, z: 1.5, rx: -38, rz: 7 }, out: { x: -13, rz: -14 }, spring: [3, 0.3], view: { sway: 6, pitch: -8 } },
    gallery:   { unit: "piece", pose: "row", face: "serif", plate: "line", past: 0.45, next: 0.2, spring: [2.6, 0.38], view: { yaw: 24, sway: 5 } },
    globe:     { unit: "piece", pose: "globe", face: "serifBold", past: 0.15, next: 0.08, spring: [2.6, 0.34], view: { sway: 5, roll: 8 } },
    whirl:     { fade: 90, slow: 380, unit: "piece", pose: "whirl", face: "heavy", past: 0, next: 0, spring: [2.8, 0.36], view: { sway: 2 } },
    summit:    { unit: "piece", pose: "summit", face: "heavy", thick: 5, past: 0.4, next: 0, from: { z: -5, s: 0.6 }, spring: [2.8, 0.34], view: { yaw: 18, pitch: -14, sway: 4 } },

    // The whole line, on a surface or in a position
    accordion: { pose: "accordion", set: "left", face: "heavy", from: { ry: 50 }, view: { sway: 7, pitch: -4 } },
    ladder:    { pose: "flat", set: "column", face: "heavy", byRow: true, lead: 1.3, plate: "rule", from: { rx: -96, py: -1 }, idle: { rx: 15 }, spring: [2.4, 0.16], view: { sway: 5, yaw: 16 } },
    doors:     { pose: "ajar", face: "serifBold", from: { ry: -104, px: -1 }, idle: { ry: 11 }, spring: [2.6, 0.2], view: { sway: 5 } },
    swarm:     { gap: 0.5, pose: "float", set: "grand", face: "serifBold", lead: 1.42, scatter: true, from: { x: 5, y: 3, z: 5, rz: 60, rx: 70 }, idle: { y: 0.1, rz: 3, ry: 9 }, spring: [2.4, 0.34], view: { sway: 6 } },
    slam:      { gap: 0.34, pose: "knocked", set: "grand", face: "heavy", lead: 1.2, from: { z: 7 }, spring: [4.6, 0.34], view: { sway: 6, roll: -4 } },
    cards:     { firm: true, pose: "flat", face: "plain", plate: "solid", from: { ry: 178, s: 0.4 }, idle: { ry: 9 }, spring: [2.6, 0.24], view: { sway: 6 } },
};

function deg(a) { return a * Math.PI / 180; }
// Where the pieces of a line stand. `c` has n, W, H, size and `items`, each with w,
// h, and in a block x, y from its middle (row, column share u -1..1, v -1..1).
// Every pose is { x, y, z, rx, ry, rz }; the view goes to it and turns to face it.
var poses = {
    flat: function (c, p) { return { x: p.x, y: p.y }; },
    ring: function (c, p, i) {
        var a = 46 * i, r = c.wide / (2 * Math.tan(deg(23))) * 1.12;
        return { x: r * Math.sin(deg(a)), z: r * Math.cos(deg(a)) - r, ry: a };
    },
    inside: function (c, p, i) {
        var a = 44 * i, r = c.wide / (2 * Math.tan(deg(22))) * 1.1;
        return { x: r * Math.sin(deg(a)), z: r - r * Math.cos(deg(a)), ry: -a };
    },
    treads: function (c, p, i) {
        var k = Math.floor(i / 2), d = Math.max(c.tall, c.H * 0.3) * 1.15;
        return i % 2 ? { y: k * d + d * 0.5, z: k * d + d * 0.5, rx: 78 } : { y: k * d, z: k * d };
    },
    helix: function (c, p, i) {
        var a = 52 * i, r = c.wide * 0.72;
        return { x: r * Math.sin(deg(a)), y: i * Math.max(c.tall, c.H * 0.2) * 0.85, z: r * Math.cos(deg(a)) - r, ry: a };
    },
    cube: function (c, p, i) {
        var a = 90 * i, r = c.wide / 2;
        return { x: r * Math.sin(deg(a)), z: r * Math.cos(deg(a)) - r, ry: a };
    },
    prism: function (c, p, i) {
        var a = 90 * i, r = c.tall / 2;
        return { y: r * Math.sin(deg(a)), z: r * Math.cos(deg(a)) - r, rx: -a };
    },
    deck: function (c, p, i) { return { rz: (noise(i, 31) - 0.5) * 7 }; },
    row: function (c, p, i) { return { x: p.along }; },
    globe: function (c, p, i) {
        var a = 40 * i, b = 26 * Math.sin(i * 1.9), r = c.wide * 1.35;
        return { x: r * Math.sin(deg(a)) * Math.cos(deg(b)), y: r * Math.sin(deg(b)), z: r * Math.cos(deg(a)) * Math.cos(deg(b)) - r, ry: a, rx: -b };
    },
    whirl: function (c, p, i) { return { x: (i % 2 ? 0.55 : -0.55) * c.W, y: (i % 4 < 2 ? 0.4 : -0.4) * c.H, z: -i * c.W * 0.9, rz: i * 34 }; },
    summit: function (c, p, i) { return { x: p.along * 0.55, y: -i * c.tall * 1.25, z: -i * c.size * 1.6 }; },
    accordion: function (c, p, i) { return { x: p.x, y: p.y, ry: (p.nth % 2 ? 1 : -1) * 44 }; },
    ajar: function (c, p) { return { x: p.x, y: p.y, ry: (p.nth % 2 ? -1 : 1) * 17 }; },
    knocked: function (c, p, i) { return { x: p.x, y: p.y, rz: (noise(i, 36) - 0.5) * 9 }; },
    float: function (c, p, i) {
        return { x: p.x, y: p.y + (noise(i, 37) - 0.5) * c.size * 0.16, z: (noise(i, 38) - 0.5) * c.size * 1.1, rz: (noise(i, 39) - 0.5) * 8 };
    }
};

// ── Letters ─────────────────────────────────────────────────────────────────
// from     where a letter comes from: x, y in type sizes, r degrees, sx, sy, a
// order    which goes first: "left", "right", "middle", "edges", "any", "turns"
// ease     "back", "spring", "bounce", "out"
// spread   share of the time the letters start one after another, time in ms
// path     "flat", "arch", "bowl", "wave", "slope", "ring"
// idle     what goes on once it is there: "ripple", "hop", "breathe", "seesaw"
var letters = {
    rise:     { face: "heavy", from: { y: 1.1 }, clip: true, order: "left", ease: "out", spread: 0.55, time: 520 },
    hail:     { set: "grand", face: "heavy", from: { y: -0.9, r: 10, a: 0 }, order: "any", ease: "bounce", spread: 0.45, time: 760 },
    zipper:   { set: "left", face: "plain", from: { y: 0.95, a: 0 }, order: "left", turns: true, ease: "out", spread: 0.6, time: 520 },
    bloom:    { set: "grand", face: "serifBold", from: { sx: 0, sy: 0, r: -30 }, order: "middle", ease: "back", spread: 0.5, time: 620 },
    marbles:  { set: "left", face: "heavy", from: { x: 3.2, r: 360, a: 0 }, order: "left", ease: "back", spread: 0.4, time: 760 },
    taffy:    { set: "column", face: "heavy", from: { sy: 0, sx: 1.25 }, foot: true, order: "left", ease: "spring", spread: 0.45, time: 900 },
    confetti: { face: "serifBold", from: { x: 1.1, y: 0.9, r: 140, sx: 0.4, sy: 0.4, a: 0 }, any: true, order: "any", ease: "out", spread: 0.4, time: 700 },
    topple:   { set: "left", face: "heavy", from: { r: 58, a: 0 }, foot: true, corner: true, order: "left", ease: "bounce", spread: 0.75, time: 800 },
    rainbow:  { face: "heavy", path: "arch", from: { y: 1.2, r: 40, a: 0 }, order: "left", ease: "back", spread: 0.5, time: 620 },
    hammock:  { face: "serifBold", path: "bowl", from: { y: -1.2, a: 0 }, order: "edges", ease: "spring", spread: 0.35, time: 900, idle: "seesaw" },
    tide:     { face: "serifBold", path: "wave", from: { y: 0.7, a: 0 }, order: "left", ease: "out", spread: 0.6, time: 620, idle: "ripple" },
    slope:    { set: "grand", face: "heavy", path: "slope", from: { x: 1.6, y: 0.3, a: 0 }, order: "left", ease: "back", spread: 0.4, time: 560 },
    hop:      { face: "plain", from: { y: 0.12, a: 0.0 }, order: "left", ease: "out", spread: 0.3, time: 300, idle: "hop" },
    breathe:  { set: "band", face: "serif", from: { x: 0, a: 0 }, order: "middle", ease: "out", spread: 0.2, time: 900, idle: "breathe" }
};

// ── Lens ────────────────────────────────────────────────────────────────────
// mode     which of lens.frag's; strength of it as the line comes, and what stays
//          for as long as it is there
var lens = {
    water:    { mode: 0, face: "serifBold", come: 1.6, stay: 0.32 },
    twist:    { set: "grand", mode: 1, face: "heavy", come: 1, stay: 0.05 },
    bubble:   { mode: 2, face: "heavy", come: 1, stay: 1 },
    fluted:   { set: "column", mode: 3, face: "heavy", come: 1, stay: 0.11 },
    melt:     { set: "band", mode: 4, face: "heavy", come: 1, stay: 0 },
    mosaic:   { set: "left", mode: 5, face: "heavy", come: 1, stay: 0 },
    dots:     { set: "grand", mode: 6, face: "heavy", come: 1, stay: 0.16 },
    slits:    { set: "column", mode: 7, face: "heavy", come: 1, stay: 0.07 },
    bleed:    { mode: 8, face: "serifBold", come: 1, stay: 0.28 },
    flag:     { set: "band", mode: 9, face: "heavy", come: 1.3, stay: 0.62 },
    trails:   { set: "left", mode: 10, face: "heavy", come: 1, stay: 0.3 },
    fringe:   { set: "grand", mode: 11, face: "heavy", come: 1.2, stay: 0.32 }
};

// ── What goes on while a line is there ──────────────────────────────────────
// path    the view's way through the line, evenly spaced from its first word to
//         the next line: [yaw, pitch, roll, zoom] in space, [x, y in type sizes,
//         roll, zoom] for the others
// track   how far the view goes along with the word being sung, 0..1
// focus   how far, in type sizes a word, the others stand back from that word
// flex    how much the surface the words stand on folds and opens
// hit     what each word sung does to the line, as in `from`; see FolioKnock
// live    letters: what they never stop doing. `wave` is from letter to letter
// roam    lens: how strong the lens is that wanders over the line
// out     how the line goes: like `from`
var acts = {
    carousel:  { path: [[-10, 5, -2, 0.94], [8, -5, 2, 1.1]], hit: { z: 0.4, ry: 5 } },
    panorama:  { path: [[-8, 6, 0, 1.12], [9, -5, 0, 0.98]], hit: { z: 0.5 } },
    treads:    { path: [[12, 4, 0, 1.08], [-12, -6, 0, 1]], hit: { y: 0.14, rx: -6 } },
    helix:     { path: [[-12, 8, 4, 1], [12, -8, -4, 1.1]], hit: { z: 0.4, rz: 3 } },
    cube:      { path: [[-8, -6, -3, 0.94], [6, 6, 3, 1.05]], hit: { rx: 6, z: 0.3 } },
    prism:     { path: [[10, 6, 3, 0.94], [-10, -5, -3, 1.05]], hit: { ry: 7, z: 0.3 } },
    deck:      { path: [[16, 6, -3, 0.96], [-14, -6, 3, 1.1]], hit: { rz: 3, z: 0.4 } },
    gallery:   { path: [[8, 4, 0, 1.1], [-34, -4, 0, 1]], hit: { z: 0.4 } },
    globe:     { path: [[-10, 0, -8, 1], [10, 0, 6, 1.1]], hit: { z: 0.5 } },
    whirl:     { path: [[0, 0, -9, 0.94], [0, 0, 9, 1.14]], hit: { z: 0.5, rz: -3 } },
    summit:    { path: [[-8, 10, 0, 0.96], [-30, -4, 0, 1.08]], hit: { y: -0.14 } },

    accordion: { path: [[-18, 9, 0, 1], [14, -8, 0, 1.1]], flex: 0.45, hit: { ry: 24 }, out: { ry: 92 } },
    ladder:    { path: [[-26, -20, 0, 1.06], [8, 18, 0, 1]], hit: { rx: 30 }, out: { rx: 96 } },
    doors:     { path: [[-16, 6, 0, 1], [16, -6, 0, 1.12]], hit: { ry: 30 }, out: { ry: -100 } },
    swarm:     { path: [[-12, 0, -8, 0.94], [12, 0, 8, 1.14]], hit: { z: 1.2, rz: 9 }, out: { z: 6, rz: 60, y: -3 } },
    slam:      { path: [[-9, 10, 7, 1.14], [9, -8, -4, 1]], hit: { z: -1.4, rz: 4 }, out: { y: 6, rz: 24 } },
    cards:     { path: [[-16, 10, 0, 1], [16, -8, 0, 1.08]], hit: { ry: 34, z: 0.4 }, out: { ry: 90 } },

    rise:      { path: [[0.3, 0.2, -1.5, 1.08], [-0.2, -0.15, 1.5, 1]], live: { y: 0.05, wave: 0.55 }, hit: { y: -0.34 } },
    hail:      { path: [[-0.2, -0.3, 2, 0.96], [0.2, 0.2, -2, 1.08]], live: { r: 3.5, wave: 2.4 }, hit: { y: -0.4, r: 12 } },
    zipper:    { path: [[0.5, 0, 0, 1.08], [-0.4, 0, 0, 1]], live: { y: 0.075, wave: 3.14159 }, hit: { y: -0.3 } },
    bloom:     { path: [[0, 0, -4, 0.92], [0, 0, 4, 1.08]], live: { s: 0.07, wave: 0.7 }, hit: { s: 0.34 } },
    marbles:   { path: [[-0.5, 0, 2, 1], [0.4, 0, -2, 1.06]], live: { r: 9, wave: 0.35 }, hit: { x: 0.06, r: 42 } },
    taffy:     { path: [[0, 0.3, 0, 1.08], [0, -0.3, 0, 0.98]], live: { sy: 0.13, wave: 0.6 }, hit: { sy: 0.5, sx: -0.08 } },
    confetti:  { path: [[0.3, 0.2, 3, 0.96], [-0.3, -0.2, -3, 1.08]], live: { y: 0.07, r: 6, wave: 2.7 }, hit: { y: -0.36, r: -26 } },
    topple:    { path: [[0.4, 0, -3, 1.04], [-0.3, 0, 3, 1]], live: { r: 5, wave: 0.25 }, hit: { r: 24 } },
    rainbow:   { path: [[0, 0, -13, 1], [0, 0, 13, 1.06]], live: { y: 0.05, wave: 0.8 }, hit: { y: -0.4 } },
    hammock:   { path: [[-0.4, 0, -5, 1], [0.4, 0, 5, 1.06]], live: { y: 0.04, wave: 0.5 }, hit: { y: 0.32 } },
    tide:      { path: [[0.5, 0, 3, 1.06], [-0.5, 0, -3, 1]], live: { r: 4, wave: 0.5 }, hit: { y: -0.3 } },
    slope:     { path: [[-0.5, 0.3, 7, 1.04], [0.4, -0.2, -4, 1]], live: { x: 0.03, y: 0.04, wave: 0.9 }, hit: { x: 0.14, y: -0.24 } },
    hop:       { path: [[0, 0.2, -2, 0.96], [0, -0.2, 2, 1.08]], live: { y: 0.05, wave: 1.2 }, hit: { y: -0.5 } },
    breathe:   { path: [[0, 0, 0, 0.94], [0, 0, 0, 1.12]], live: { s: 0.03, y: 0.03, wave: 0.4 }, hit: { s: 0.13 } },

    water:     { path: [[-0.4, 0, -3, 1], [0.4, 0, 3, 1.1]], hit: { y: -0.14, s: 0.06 }, roam: 0.9 },
    twist:     { path: [[0, 0, 5, 0.96], [0, 0, -5, 1.08]], hit: { r: 8, s: 0.12 }, roam: 0.5 },
    bubble:    { path: [[0.4, 0.2, 0, 1.12], [-0.3, -0.2, 0, 1]], hit: { s: 0.14 }, roam: 0 },
    fluted:    { path: [[-0.7, 0, 0, 1.04], [0.7, 0, 0, 1.04]], hit: { s: 0.12 }, roam: 0.55 },
    melt:      { path: [[0, -0.4, 0, 1.1], [0, 0.2, 0, 1]], hit: { y: 0.22, s: 0.1 }, roam: 0.6 },
    mosaic:    { path: [[0.4, 0, 0, 0.94], [-0.3, 0, 0, 1.1]], hit: { s: 0.18 }, roam: 0.7 },
    dots:      { path: [[0, 0, -4, 1.08], [0, 0, 4, 0.98]], hit: { s: 0.16 }, roam: 0.6 },
    slits:     { path: [[0, 0.3, 0, 1], [0, -0.3, 0, 1.12]], hit: { x: 0.16, s: 0.08 }, roam: 0.4 },
    bleed:     { path: [[0.2, 0.2, 2, 1], [-0.2, -0.2, -2, 1.14]], hit: { s: 0.12 }, roam: 1 },
    flag:      { path: [[-0.4, 0.2, -4, 1], [0.3, -0.2, 3, 1.1]], hit: { y: -0.24 }, roam: 0.6 },
    trails:    { path: [[0.9, 0.2, 0, 1.06], [-0.6, -0.2, 0, 1]], hit: { x: -0.2, s: 0.08 }, roam: 0.7 },
    fringe:    { path: [[-0.2, 0, 3, 1.1], [0.2, 0, -3, 1]], hit: { s: 0.18, r: -4 }, roam: 0.8 }
};
// Where on its way the view is at `u`, 0..1, slowing down at each stop.
function along(path, u) {
    if (!path)
        return [0, 0, 0, 1];
    var at = Math.max(0, Math.min(1, u)) * (path.length - 1), i = Math.min(path.length - 2, Math.floor(at)), f = at - i;
    // Straight on where there is only one way to go; the ends are never at rest.
    f = path.length > 2 ? f * f * (3 - 2 * f) * 0.6 + f * 0.4 : f + 0.12 * Math.sin(2 * Math.PI * f);
    return path[i].map(function (v, n) { return v + (path[i + 1][n] - v) * f; });
}

// ── All of them, for folio.js ───────────────────────────────────────────────
function row(engine, id, label, pace, most, least) {
    var scene = { id: id, label: label, pace: pace, kit: engine };
    if (most)
        scene.most = most;
    if (least)
        scene.least = least;
    return scene;
}
var scenes = [
    // The plays in stage.js
    row("stage", "train", "Train", [1, 2], 3.4), row("stage", "bridge", "Bridge", [1, 2], 3.4),
    row("stage", "hoist", "Crane", [1, 2], 3.4), row("stage", "lift", "Lift", [0, 1], 3),
    row("stage", "factory", "Factory", [1, 2], 3.4), row("stage", "slots", "Slot machine", [1, 2], 3.6),
    row("stage", "wheel", "Big wheel", [0, 1], 3.4), row("stage", "drawers", "Drawers", [0, 1, 2]),
    row("stage", "gates", "Swing doors", [1, 2], 3.4), row("stage", "city", "City", [1, 2], 3.4),
    row("stage", "balance", "Balance", [0, 1], 3), row("stage", "orbit", "Orbit", [0, 1], 3),
    row("stage", "strike", "Strike", [2], 3.2), row("stage", "leporello", "Folding card", [0, 1], 3.4),
    row("stage", "turnstile", "Turnstile", [1, 2], 3.4), row("stage", "gondola", "Cable car", [0, 1], 3),
    row("stage", "popup", "Pop-up book", [0, 1], 3.6), row("stage", "highway", "Highway", [1, 2], 3),
    row("stage", "record", "Record", [0, 1, 2], 3), row("stage", "keys", "Keys", [0, 1, 2]),
    row("stage", "chess", "Chess", [1, 2], 3.4), row("stage", "balloons", "Balloons", [0], 3),
    // and in plays.js
    row("stage", "regatta", "Regatta", [0, 1], 3), row("stage", "swings", "Swings", [0, 1], 3.4),
    row("stage", "typewriter", "Typewriter", [0, 1, 2], 3.6), row("stage", "film", "Film strip", [1, 2], 3.4),
    row("stage", "theatre", "Theatre", [0, 1], 3), row("stage", "escalator", "Escalator", [1, 2], 3.2),
    row("stage", "banner", "Sky banner", [0, 1], 3.2), row("stage", "toaster", "Toaster", [1, 2], 3.4),
    row("stage", "shelf", "Bookshelf", [0, 1], 3), row("stage", "laundry", "Clothes line", [0, 1], 3.2),
    row("stage", "jackbox", "Jack-in-the-box", [1, 2], 3.2), row("stage", "totem", "Totem", [1, 2], 3.4),
    row("stage", "windmill", "Windmill", [0, 1], 3.2), row("stage", "flipchart", "Flip chart", [0, 1, 2], 3.4),
    row("stage", "signpost", "Signpost", [0, 1, 2], 3.4), row("stage", "pillars", "Bouncing ball", [1, 2], 3.4),
    row("stage", "nest", "Nested boxes", [1, 2], 3.2), row("stage", "parachute", "Parachutes", [0, 1], 3),
    row("stage", "ruler", "Folding rule", [0, 1, 2], 3.4), row("stage", "trapdoor", "Trapdoor", [2], 3.4),
    row("stage", "coaster", "Roller coaster", [1, 2], 3.4), row("stage", "fan", "Fan", [0, 1], 3.4),
    row("stage", "pulley", "Pulley", [0, 1, 2], 3.2), row("stage", "pistons", "Engine", [1, 2], 3.4),
    // Recipes from here on
    row("space", "carousel", "Carousel", [1, 2], 3),
    row("space", "panorama", "Panorama", [0, 1], 3),
    row("space", "treads", "Treads", [1], 2.8), row("space", "helix", "Helix", [0, 1], 2.8),
    row("space", "cube", "Cube", [1, 2], 3), row("space", "prism", "Prism", [1, 2], 3),
    row("space", "deck", "Deck", [1, 2], 3), row("space", "gallery", "Gallery", [0, 1], 2.8),
    row("space", "globe", "Globe", [0, 1], 2.8),
    row("space", "whirl", "Whirl", [1, 2], 2.8), row("space", "summit", "Summit", [1, 2], 2.8),
    row("space", "accordion", "Accordion", [1, 2], 4.25),
    row("space", "ladder", "Ladder", [1, 2], 4.25),
    row("space", "doors", "Doors", [0, 1], 3.4),
    row("space", "swarm", "Swarm", [1, 2], 3), row("space", "slam", "Slam", [2], 4.25),
    row("space", "cards", "Cards", [1, 2], 3.6),
    row("letters", "rise", "Rise", [0, 1, 2], 4.25), row("letters", "hail", "Hail", [2], 3),
    row("letters", "zipper", "Zipper", [1, 2], 3.6), row("letters", "bloom", "Bloom", [0, 1], 3),
    row("letters", "marbles", "Marbles", [1, 2], 2.6), row("letters", "taffy", "Taffy", [1, 2], 3.2),
    row("letters", "confetti", "Confetti", [1, 2], 2.8), row("letters", "topple", "Topple", [1, 2], 3),
    row("letters", "rainbow", "Rainbow", [0, 1], 3), row("letters", "hammock", "Hammock", [0], 2.6),
    row("letters", "tide", "Tide", [0, 1], 3), row("letters", "slope", "Slope", [1, 2], 3.6),
    row("letters", "hop", "Hop", [1, 2], 0, 2.6), row("letters", "breathe", "Breathe", [0], 2.4),
    row("lens", "water", "Water", [0], 3), row("lens", "twist", "Twist", [1, 2], 3.4),
    row("lens", "bubble", "Bubble", [0, 1], 3), row("lens", "fluted", "Fluted glass", [0, 1], 3.6),
    row("lens", "melt", "Melt", [0, 1], 3.4), row("lens", "mosaic", "Mosaic", [1, 2], 3.6),
    row("lens", "dots", "Dots", [1, 2], 3.6), row("lens", "slits", "Slits", [2], 3.6),
    row("lens", "bleed", "Bleed", [0, 1], 3), row("lens", "flag", "Flag", [0, 1], 3),
    row("lens", "trails", "Trails", [2], 3.6), row("lens", "fringe", "Fringe", [1, 2], 4.25)
];
// Which engine plays a scene.
var engines = {};
scenes.forEach(function (scene) { engines[scene.id] = scene.kit; });
