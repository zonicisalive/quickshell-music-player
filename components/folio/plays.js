.pragma library
.import "folio.js" as Folio
.import "stage.js" as Stage

// More of Folio's 3D plays, told the same way; stage.js says how.

var M = Stage.M, X = Stage.X, Y = Stage.Y, Z = Stage.Z, S = Stage.S;
var chain = Stage.chain, wide = Stage.wide, rnd = Stage.rnd, hold = Stage.hold, soft = Stage.soft, out = Stage.out, into = Stage.into;
var spring = Stage.spring, swing = Stage.swing, bounce = Stage.bounce, steps = Stage.steps, each = Stage.each, sized = Stage.sized, share = Stage.share, block = Stage.block;
var carried = Folio.carried;

// From p to q, for a thing that is `len` wide: ropes, rods and rails, so that they
// begin and end where what they hold does.
function rod(p, q, len) {
    var x = q.x - p.x, y = q.y - p.y, z = q.z - p.z, L = Math.max(0.01, Math.sqrt(x * x + y * y + z * z));
    x /= L; y /= L; z /= L;
    var flat = Math.sqrt(x * x + y * y), a = flat < 0.001 ? 0 : -y / flat, b = flat < 0.001 ? 1 : x / flat, k = L / len;
    return [x * k, a, -z * b, (p.x + q.x) / 2, y * k, b, z * a, (p.y + q.y) / 2, z * k, 0, x * b - y * a, (p.z + q.z) / 2, 0, 0, 0, 1];
}
function spot(x, y, z) { return { x: x, y: y, z: z || 0 }; }
// How long word i has been sung, `lead` early; and how far it is past its turn, 0..1.
function since(c, now, i, lead) { return now - c.t[i] + (lead || 0); }
function past(c, now, i, lead, time) { return i + 1 < c.n ? hold((now - c.t[i + 1] + lead) / time) : 0; }
function count(c, now, time, lead) { return steps(c, now, function (i) { return i; }, time, lead); }
// Marks for the faces of things: n in a row, planks across or upright, a bolt in each corner.
function dots(n, y, size, a, from, to) { return ups(n, y, size, size, a, from, to, 1); }
function ups(n, y, w, h, a, from, to, round) {
    var all = [];
    from = from === undefined ? 0.05 : from;
    to = to === undefined ? 1 - from : to;
    for (var k = 0; k < n; k++)
        all.push([from + (to - from) * (n < 2 ? 0.5 : k / (n - 1)), y, w, h, a, round || 0]);
    return all;
}
function planks(n, a, thick) { var all = []; for (var k = 1; k < n; k++) all.push([0.5, k / n, -1, thick || 0.02, a]); return all; }
function bolts(size, a, x, y) { return [[x, y], [1 - x, y], [x, 1 - y], [1 - x, 1 - y]].map(function (p) { return [p[0], p[1], size, size, a, 1]; }); }
// A wheel's rim and hub.
function rim(a) { return [[0.5, 0.5, 0.84, 0.84, a, 1], [0.5, 0.5, 0.68, 0.68, -a, 1], [0.5, 0.5, 0.26, 0.26, a, 1]]; }
// A bird, sitting: its feet are at 0, 0. All of its parts have role 9 and a place, for put().
function bird(U, x, y, z, side) {
    var r = U * 0.055;
    return [{ kind: "panel", w: r * 1.5, h: r * 0.42, ink: 0.65, role: 9, x: x - side * r * 1.35, y: y - r * 1.15, z: z - 1, rz: side * 24, radius: 0.4, fine: true, over: 60 },
        { kind: "disc", w: r * 2, h: r * 1.5, ink: 0.85, role: 9, x: x, y: y - r * 0.95, z: z, rz: side * 18, fine: true, over: 61 },
        { kind: "panel", w: r * 0.42, h: r * 0.42, ink: 0.5, role: 9, x: x + side * r * 1.38, y: y - r * 1.75, z: z, rz: 45, radius: 0, fine: true, over: 61, nod: true },
        { kind: "disc", w: r * 1.1, h: r * 1.1, ink: 0.85, role: 9, x: x + side * r * 0.85, y: y - r * 1.85, z: z + 1, fine: true, over: 62, nod: true, marks: [[side > 0 ? 0.62 : 0.38, 0.42, 0.18, 0.18, -0.9, 1]] }];
}
function put(it, base, drift) {
    var m = M(it.x || 0, (it.y || 0) + (it.nod ? it.h * 0.12 * Math.max(0, Math.sin((drift || 0) * 2.3)) : 0), it.z || 0);
    if (base)
        m = chain(base, m);
    return it.rz || it.rx || it.ry ? chain(m, Z(it.rz || 0), Y(it.ry || 0), X(it.rx || 0)) : m;
}
// Things side by side with a gap between: the middle of each, into `at`.
function row(widths, gap) {
    var x = 0;
    return widths.map(function (w) { var mid = x + w / 2; x += w + gap; return mid; });
}

var plays = {
    // A regatta: every word is a sail, on waves cut out of card.
    regatta: {
        gather: 0.9,
        face: "heavy",
        build: function (c) {
            var h = c.U * 0.36, things = [];
            each(c, function (i) {
                var size = sized(c, i, c.W * 0.46, h * 0.54), w = size * c.em[i] + h * 0.4;
                function add(kind, w, tall, y, ink, more) { things.push(Object.assign({ kind: kind, w: w, h: tall * h, y: y * h, ink: ink, i: i, role: 0, x: 0, z: 0 }, more)); }
                add("box", w * 1.1 + h * 0.2, 0.2, 0, 0.85, { d: h * 0.36, marks: [[0.5, 0.14, -1, 0.1, -0.45], [0.5, 0.86, -1, 0.05, -0.3]].concat(dots(5, 0.5, 0.4, -0.75, 0.2)), tops: planks(4, -0.25, 0.03) });
                add("box", w * 0.8, 0.14, 0.17, 0.65, { d: h * 0.28, marks: [[0.5, 0.3, -1, 0.16, 0.6]] });
                add("box", h * 0.05, 1.6, -0.9, 0.6, { d: h * 0.05, z: -h * 0.06 });
                add("box", w * 1.03, 0.045, -1.3, 0.6, { d: h * 0.045 });
                add("panel", w, 1, -0.78, 1, { word: i, size: size, inner: true, z: h * 0.01, radius: 0, marks: ups(3, 0.5, 0.008, 0.9, -0.16, 0.25).concat(bolts(0.035, -0.6, 0.02, 0.04)) });
                // Stays from the top of the mast to bow and stern, and a lookout.
                [-1, 1].forEach(function (side) { things.push({ kind: "panel", w: h, h: Math.max(1.5, h * 0.01), ink: 0.55, i: i, role: 3, x: side * w * 0.6, radius: 0, fine: true }); });
                things.push({ kind: "disc", w: h * 0.13, h: h * 0.13, y: -h * 0.17, x: w * 0.55, z: h * 0.05, ink: 0.95, i: i, role: 0, fine: true }, { kind: "box", w: h * 0.12, h: h * 0.12, d: h * 0.08, y: -h * 0.09 + h * 0.02, x: w * 0.55, z: h * 0.03, ink: 0.5, i: i, role: 0, fine: true });
                [-1, 1].forEach(function (side) { add("panel", 2, 0.2, -0.19, 0.7, { x: side * w * 0.44, radius: 0 }); });
                add("panel", h * 0.3, 0.13, -1.62, 0.85, { x: h * 0.17, z: -h * 0.06, radius: 0 });
            });
            things.push({ kind: "disc", w: h * 1.1, h: h * 1.1, ink: 0.2, role: 4, under: true, fine: true, marks: [[0.36, 0.4, 0.16, 0.16, -0.3, 1], [0.62, 0.62, 0.24, 0.24, -0.3, 1], [0.66, 0.3, 0.1, 0.1, -0.3, 1]] });
            // The sea, three sheets of it one before the other, the nearer two with crests.
            [[-1.1, -0.2, 0.12], [0.5, 0.05, 0.24], [1.15, 0.2, 0.36]].forEach(function (one, k) {
                things.push({ kind: "panel", w: c.W * 4, h: c.U * 1.6, ink: one[2], role: 1, z: one[0] * h, y: one[1] * h + c.U * 0.8, radius: 0, k: k });
                for (var q = 0; k > 0 && q < 13; q++)
                    things.push({ kind: "disc", w: h * 0.6, h: h * 0.3, ink: one[2], role: 2, z: one[0] * h + 0.5, y: one[1] * h + h * 0.03, q: q - 6, k: k, fine: k === 1 });
            });
            return { things: things, h: h, D: c.W * 0.84 };
        },
        frame: function (c, s, now, drift) {
            var h = s.h, go = count(c, now, 0.85), u = share(c, now), x = go * s.D, crest = h * 0.52;
            return {
                look: { x: x, y: -h * 0.42, pitch: -7 + 3 * Math.sin(drift * 0.7), yaw: c.side * (15 - 28 * u), roll: 1.4 * Math.sin(drift * 0.9), zoom: 0.96 + 0.06 * u },
                poses: s.things.map(function (it) {
                    if (it.role === 4)
                        return { m: M(x - c.side * c.W * 0.34, -h * 1.5, -c.W * 0.7) };
                    if (it.role === 1 || it.role === 2) {
                        var flow = (it.k === 1 ? 1 : -1) * drift * h * 0.35, lap = Math.sin(drift * 1.5 + it.k * 2) * h * 0.03;
                        return { m: M(it.role === 1 ? x : Math.round((x - flow) / crest) * crest + flow + it.q * crest, it.y + lap, it.z) };
                    }
                    if (Math.abs(it.i - go) > 1.6)
                        return null;
                    // They heel over as the wind takes them on the beat.
                    var heel = 3.5 * Math.sin(drift * 1.3 + it.i * 2) + 10 * swing(since(c, now, it.i, 0.1), 0.7, 1.7);
                    if (it.role === 3)
                        return { m: chain(M(it.i * s.D, h * 0.05 * Math.sin(drift * 1.8 + it.i * 2.2), 0), Z(heel * c.side), rod(spot(0, -h * 1.66, -h * 0.06), spot(it.x, -h * 0.1, -h * 0.06), h)) };
                    return { m: chain(M(it.i * s.D, h * 0.05 * Math.sin(drift * 1.8 + it.i * 2.2), 0), Z(heel * c.side), M(it.x, it.y, it.z)) };
                })
            };
        }
    },

    // Swings on one long beam, and singing pushes them.
    swings: {
        gather: 0.6,
        face: "heavy",
        build: function (c) {
            var h = c.U * 0.27, L = c.U * 0.42, widths = [], sizes = [], things = [];
            each(c, function (i) { sizes.push(sized(c, i, c.W * 0.46, h * 0.6)); widths.push(sizes[i] * c.em[i] + h * 0.42); });
            var at = row(widths, h * 0.6), end = at[c.n - 1] + widths[c.n - 1] / 2, thin = Math.max(2, h * 0.018);
            each(c, function (i) {
                things.push({ kind: "box", w: widths[i], h: h, d: h * 0.14, word: i, size: sizes[i], ink: i % 2 ? 0.86 : 1, i: i, role: 0, inner: true, marks: bolts(0.1, -0.7, 0.12, 0.14).concat([[0.5, 0.97, -1, 0.06, -0.25]]), tops: planks(3, -0.4, 0.06) });
                [-1, 1].forEach(function (side) { things.push({ kind: "panel", w: thin, h: L, ink: 0.75, i: i, role: 1, x: side * widths[i] * 0.38, radius: 0 }, { kind: "box", w: h * 0.09, h: h * 0.15, d: h * 0.15, ink: 0.85, i: i, role: 2, x: side * widths[i] * 0.38 }); });
            });
            var from = at[0] - widths[0] / 2 - h * 0.7, to = end + h * 0.7;
            things.push({ kind: "box", w: to - from, h: h * 0.1, d: h * 0.1, ink: 0.6, role: 3, x: (from + to) / 2, marks: ups(9, 0.5, 0.3, 1, -0.35, 0.03) });
            // Between the legs of either end; tufts of grass; and someone up on the beam.
            [from, to].forEach(function (x) { things.push({ kind: "box", w: c.U, h: h * 0.07, d: h * 0.07, ink: 0.5, role: 6, x: x, fine: true }); });
            things = things.concat(bird(c.U, from + h * 0.5, -L - h * 0.47, 0, 1));
            // A pair of legs at either end, and the ground.
            [from, to].forEach(function (x) { [-1, 1].forEach(function (side) { things.push({ kind: "box", w: c.U, h: h * 0.09, d: h * 0.09, ink: 0.6, role: 4, x: x, side: side }); }); });
            things.push({ kind: "panel", w: to - from + h * 2, h: h * 4.4, ink: 0.13, role: 5, x: (from + to) / 2, under: true, radius: 0, marks: at.map(function (x) { return [(x - from + h) / (to - from + h * 2), 0.46, 0.34, 0.3, -0.5, 1]; }).concat(ups(12, 0.12, 0.012, 0.1, 0.5, 0.05), ups(9, 0.86, 0.014, 0.13, 0.5, 0.08)) });
            return { things: things, h: h, L: L, at: at, top: -L - h * 0.42, floor: h * 1.15 };
        },
        frame: function (c, s, now, drift) {
            var h = s.h, u = share(c, now);
            return {
                look: { x: steps(c, now, function (i) { return s.at[i]; }, 0.7), y: s.top * 0.3, pitch: -9 + 6 * Math.sin(u * 4), yaw: c.side * (24 - 44 * u), zoom: 0.96 },
                poses: s.things.map(function (it) {
                    if (it.role === 3)
                        return { m: M(it.x, s.top, 0) };
                    if (it.role === 4)
                        return { m: rod(spot(it.x, s.top, 0), spot(it.x, s.floor, it.side * h * 1.5), c.U) };
                    if (it.role === 9)
                        return { m: put(it, null, drift) };
                    if (it.role === 6)
                        return { m: rod(spot(it.x, s.top + (s.floor - s.top) * 0.62, -h * 0.93), spot(it.x, s.top + (s.floor - s.top) * 0.62, h * 0.93), c.U) };
                    if (it.role === 5)
                        return { m: chain(M(it.x, s.floor, 0), X(90)) };
                    if (it.role === 2)
                        return { m: M(s.at[it.i] + it.x, s.top, 0) };
                    // Out towards the viewer and back, the words kept upright a little.
                    var a = 4 * Math.sin(drift * 1.7 + it.i * 1.9) + 38 * swing(since(c, now, it.i, 0.22), 0.6, 0.95), arm = chain(M(s.at[it.i], s.top, 0), X(a));
                    return { m: it.role === 1 ? chain(arm, M(it.x, s.L / 2, 0)) : chain(arm, M(0, s.L, 0), X(-a * 0.55), M(0, h / 2, 0)) };
                })
            };
        }
    },

    // A typewriter: the paper goes along and up, and a hammer sets every word.
    typewriter: {
        face: "serifBold",
        build: function (c) {
            var U = c.U, fit = block(c, c.W * 0.66, U * 0.62, { gap: 0.36, lead: 1.34, maxSize: U * 0.17, center: false }), P = Math.max(c.W * 0.56, fit.width + U * 0.16), tall = fit.height + U * 0.3, B = Math.min(c.W * 0.7, U * 1.2);
            var things = [{ kind: "panel", w: P, h: tall, ink: 0.07, edge: true, role: 1, radius: 0, marks: [[0.045, 0.5, 0.006, 1, 0.22]] }];
            each(c, function (i) { things.push({ kind: "word", word: i, size: fit.words[i].size, i: i, role: 0, over: 60 }); });
            function part(kind, w, h, d, x, y, z, ink, more) { things.push(Object.assign({ kind: kind, w: w, h: h, d: d, x: x, y: y, z: z, ink: ink, role: 5 }, more)); }
            // The carriage: its roller, a knob at either end, the lever, and the rod that
            // holds the paper down.
            part("box", P * 1.08, U * 0.1, U * 0.1, 0, 0, 0, 0.9, { role: 2, marks: planks(5, -0.22, 0.03) });
            part("box", P * 1.16, U * 0.035, U * 0.17, 0, U * 0.07, -U * 0.01, 0.5, { role: 2 });
            [-1, 1].forEach(function (side) {
                part("box", U * 0.03, U * 0.17, U * 0.15, side * P * 0.555, U * 0.01, 0, 0.6, { role: 2, marks: [[0.5, 0.3, 0.09, 0.09, -0.6, 1]] });
                part("box", U * 0.05, U * 0.08, U * 0.08, side * (P * 0.555 + U * 0.042), 0, 0, 0.95, { role: 2, marks: ups(4, 0.5, 0.05, 1, -0.45, 0.14) });
                part("box", U * 0.035, U * 0.045, U * 0.03, side * P * 0.3, -U * 0.082, U * 0.02, 0.35, { role: 2, over: 80, fine: true });
            });
            part("box", P * 0.98, U * 0.012, U * 0.012, 0, -U * 0.082, U * 0.02, 0.95, { role: 2, over: 70, fine: true });
            part("box", U * 0.022, U * 0.17, U * 0.022, -c.side * (P * 0.555 + U * 0.02), -U * 0.12, U * 0.08, 0.9, { role: 8, over: 60 });
            things.push({ kind: "box", w: U * 0.03, h: U * 0.36, d: U * 0.02, ink: 0.8, role: 3 }, { kind: "box", w: U * 0.09, h: U * 0.05, d: U * 0.05, ink: 1, role: 4 });
            // The body: behind, the hood with the ribbon on its two spools, and the steps
            // the keys are on.
            part("box", B * 1.06, U * 0.3, U * 0.2, 0, U * 0.24, 0, 0.5, { flanks: [[0.5, 0.5, 0.36, 0.5, -0.3, 0.3]] });
            part("box", B, U * 0.18, U * 0.14, 0, U * 0.27, U * 0.17, 0.66, { tops: [[0.5, 0.5, -0.36, 0.8, -0.75, 0.4]], marks: [[0.5, 0.5, 1.5, 0.44, -0.55, 0.3], [0.5, 0.5, 1.1, 0.08, 0.7, 1]] });
            [-1, 1].forEach(function (side) { part("disc", U * 0.14, U * 0.14, 0, side * B * 0.34, U * 0.176, U * 0.17, 0.95, { role: 7, spoke: true, marks: [[0.5, 0.5, 0.86, 0.86, -0.25, 1]], over: 30 }); });
            for (var r = 0; r < 3; r++)
                part("box", B, U * (0.13 - 0.032 * r), U * 0.085, 0, U * (0.325 + 0.016 * r), U * (0.282 + 0.085 * r), 0.42 + 0.05 * r);
            part("box", B * 1.02, U * 0.05, U * 0.1, 0, U * 0.385, U * 0.545, 0.7, { marks: bolts(0.24, -0.6, 0.02, 0.5) });
            part("box", B * 0.5, U * 0.026, U * 0.045, 0, U * 0.352, U * 0.54, 0.95, { role: 6, r: 3, k: 0 });
            [-1, 1].forEach(function (side) { part("box", U * 0.08, U * 0.03, U * 0.4, side * B * 0.44, U * 0.425, U * 0.3, 0.3, { fine: true }); });
            // The hammers at rest, spread out like a fan.
            for (var q = -3; q <= 3; q++)
                part("panel", U * 0.012, U * 0.11, 0, q * U * 0.05, U * 0.174, U * 0.2, 0.85, { rx: 90, rz: 0, ry: 0, radius: 0, fine: true, over: 25 });
            for (r = 0; r < 3; r++)
                for (var k = 0; k < 10; k++)
                    things.push({ kind: "disc", w: U * 0.062, h: U * 0.062, ink: 0.97, role: 6, r: r, k: k, over: 20 + r, marks: [[0.5, 0.5, 0.84, 0.84, -0.88, 1], [0.5, 0.5, 0.1 + 0.2 * rnd(k, r), 0.38, 0.95, 0.3], [0.5, 0.31 + 0.38 * rnd(r, k), 0.36, 0.1, 0.95, 0.3]] });
            part("panel", c.W * 2.2, U * 1.5, 0, 0, U * 0.442, U * 0.2, 0.1, { rx: 90, under: true, radius: 0 });
            return { things: things, fit: fit, P: P, tall: tall, B: B };
        },
        frame: function (c, s, now, drift) {
            var U = c.U, fit = s.fit, words = fit.words, u = share(c, now);
            function midX(i) { return words[i].x + words[i].w / 2 - fit.width / 2; }
            function midY(i) { return words[i].y + words[i].h / 2; }
            // A long way back at the end of a row, a short one from word to word.
            var x = -steps(c, now, midX, 0.34, 0.36), y = steps(c, now, midY, 0.34, 0.36), base = -U * 0.05 - words[0].h * 0.56, hit = 0, jolt = 0, back_ = 0;
            for (var i = 0; i < c.n; i++) {
                var a = since(c, now, i);
                hit = Math.max(hit, a < 0 ? into(1 + a / 0.09) : 1 - out(a / 0.22));
                jolt += swing(a, 5, 12);
                // The lever goes over with a new row.
                if (i > 0 && words[i].row !== words[i - 1].row)
                    back_ = Math.max(back_, Math.sin(Math.PI * hold((a + 0.5) / 0.42)));
            }
            var arm = chain(M(0, U * 0.17, U * 0.17), X(-88 + 104 * hit)), top = base - y - U * 0.12, low = U * 0.03, back = -U * 0.06;
            return {
                look: { x: x * 0.4, y: -U * 0.03 + jolt * U * 0.006, pitch: -19 + 4 * Math.sin(u * 4), yaw: c.side * (15 - 28 * u), zoom: 0.86 },
                poses: s.things.map(function (it) {
                    if (it.role === 1)
                        return { m: chain(M(x, (top + low) / 2, back), wide(1, (low - top) / s.tall)) };
                    if (it.role === 0)
                        return since(c, now, it.i) < -0.01 ? null : { m: M(x + midX(it.i), base - y + midY(it.i), back + 1) };
                    if (it.role === 2)
                        return { m: M(x + it.x, it.y, it.z) };
                    if (it.role === 8)
                        return { m: chain(M(x + it.x, U * 0.02, it.z), Z(c.side * (-34 + 60 * back_)), M(0, -U * 0.085, 0)) };
                    if (it.role === 3)
                        return { m: chain(arm, M(0, -U * 0.18, 0)) };
                    if (it.role === 4)
                        return { m: chain(arm, M(0, -U * 0.36, 0)) };
                    if (it.role === 7)
                        return { m: chain(M(it.x, it.y, it.z), X(90), Z(-x / U * 160)) };
                    if (it.role === 5)
                        return { m: put(it) };
                    var down = hit * (it.r === 3 ? 0 : rnd(Math.floor(now * 7), it.r * 9 + it.k) < 0.12 ? 1 : 0);
                    if (it.r === 3)
                        return { m: M(0, it.y, it.z) };
                    return { m: chain(M((it.k - 4.5 + (it.r - 1) * 0.3) * s.B * 0.093, U * (0.244 + 0.032 * it.r + 0.012 * down), U * (0.284 + it.r * 0.085)), X(90)) };
                })
            };
        }
    },

    // A strip of film that is pulled down through the gate, frame by frame.
    film: {
        gather: 0.7,
        face: "plain",
        build: function (c) {
            var h = c.U * 0.5, w = c.W * 0.6, things = [];
            // A few blank frames before the first and after the last.
            for (var i = -2; i < c.n + 2; i++) {
                var word = i >= 0 && i < c.n;
                things.push(Object.assign({ kind: "panel", w: w, h: h * 0.995, ink: 1, i: i, role: 0, radius: 0, holes: true, marks: [[0.5, 0.004, -0.86, 0.008, -0.5], [0.12, 0.09, 0.05, 0.05, -0.7, 0, 45], [0.88, 0.9, 0.09, 0.03, -0.5], [0.83, 0.9, 0.02, 0.03, -0.5], [0.12, 0.92, 0.07, 0.012, -0.5], [0.12, 0.89, 0.012, 0.07, -0.5], [0.88, 0.08, 0.07, 0.012, -0.5], [0.88, 0.11, 0.012, 0.07, -0.5]] }, word ? { word: i, size: sized(c, i, w * 0.74, h * 0.4) } : {}));
            }
            [-1, 1].forEach(function (side) { things.push({ kind: "box", w: w * 1.16, h: h * 0.16, d: h * 0.16, ink: 0.5, role: 2, side: side, marks: dots(2, 0.5, 0.42, 0.55, 0.03).concat(ups(11, 0.5, 0.1, 0.5, -0.55, 0.3)) }, { kind: "box", w: h * 0.1, h: h * 1.34, d: h * 0.16, ink: 0.6, role: 3, side: side, marks: [[0.5, 0.2, 0.03, 0.03, -0.7, 1], [0.5, 0.5, 0.03, 0.26, -0.4, 1], [0.5, 0.8, 0.03, 0.03, -0.7, 1]] }, { kind: "disc", w: h * 0.42, h: h * 0.42, ink: 0.75, role: 4, side: side, spoke: true, marks: rim(-0.4), fine: true }, { kind: "box", w: h * 0.2, h: h * 0.05, d: h * 0.05, ink: 0.9, role: 5, side: side, fine: true }); });
            return { things: things, h: h, w: w, R: h / 2 / Math.tan(15 * Math.PI / 180) };
        },
        frame: function (c, s, now, drift) {
            var go = count(c, now, 0.3, 0.26), u = share(c, now), shake = 0;
            for (var i = 0; i < c.n; i++)
                shake += swing(since(c, now, i), 6, 9);
            return {
                look: { yaw: c.side * (30 - 54 * u), pitch: -6 + 12 * Math.sin(u * 3), roll: c.side * 3 * Math.cos(u * 4), y: shake * s.h * 0.02, zoom: 1 },
                poses: s.things.map(function (it) {
                    if (it.role === 2)
                        return { m: M(0, it.side * s.h * 0.75, s.h * 0.1) };
                    // The drums the holes run on, turning with the strip, and a crank on each.
                    if (it.role === 4)
                        return { m: chain(M(it.side * s.w * 0.62, 0, s.h * 0.1), Y(it.side * 90), Z(-it.side * go * 150)) };
                    if (it.role === 5)
                        return { m: chain(M(it.side * s.w * 0.62, 0, s.h * 0.1), X(-go * 150), M(it.side * s.h * 0.1, s.h * 0.15, 0)) };
                    if (it.role === 3)
                        return { m: M(it.side * (s.w * 0.58 - s.h * 0.05), 0, s.h * 0.1) };
                    // Every frame lies flat, the next one hinged to its edge.
                    var off = it.i - go;
                    return Math.abs(off) > 2.7 ? null : { m: chain(M(0, 0, -s.R), X(-off * 30), M(0, 0, s.R)), fog: 0.8 * hold(Math.abs(off) - 1.4), text: hold(1.5 - Math.abs(off)) };
                })
            };
        }
    },

    // A theatre: the curtain opens, and the words come down on wires.
    theatre: {
        gather: 0.85,
        face: "serifBold",
        build: function (c) {
            var w = c.W * 0.82, U = c.U, things = [];
            each(c, function (i) {
                var size = sized(c, i, w * 0.6, U * 0.24), cw = size * c.em[i] + U * 0.14, ch = U * (c.rows[i] > 1 ? 0.42 : 0.32);
                things.push({ kind: "box", w: cw, h: ch, d: U * 0.05, word: i, size: size, ink: i % 2 ? 0.86 : 1, i: i, role: 0, inner: true, marks: bolts(0.05, -0.5, 0.07, 0.13) });
                [-1, 1].forEach(function (side) { things.push({ kind: "panel", w: 2, h: U * 1.2, ink: 0.7, i: i, role: 1, x: side * cw * 0.4, tall: ch, radius: 0 }); });
            });
            things.push({ kind: "box", w: w * 1.12, h: U * 0.07, d: U * 0.7, ink: 0.5, role: 2, y: U * 0.4, z: -U * 0.16, tops: ups(13, 0.5, 0.012, 1, -0.4, 0.04), marks: [[0.5, 0.12, -1, 0.12, 0.5]] });
            // The set at the back, with hills and a moon, and heads in the front row.
            things.push({ kind: "panel", w: w * 0.98, h: U * 0.8, ink: 0.13, role: 2, x: 0, y: -U * 0.02, z: -U * 0.46, radius: 0, under: true, marks: [[c.side > 0 ? 0.8 : 0.2, 0.28, 0.2, 0.2, 0.3, 1], [0.1, 0.18, 0.02, 0.02, 0.6, 1], [0.32, 0.12, 0.014, 0.014, 0.6, 1], [0.55, 0.2, 0.02, 0.02, 0.6, 1], [0.7, 0.1, 0.014, 0.014, 0.6, 1]] });
            for (var g = 0; g < 7; g++)
                things.push({ kind: "disc", w: U * 0.13, h: U * 0.15, ink: 0.3, role: 5, k: g, x: (g - 3) * w * 0.16, fine: true }, { kind: "panel", w: U * 0.26, h: U * 0.2, ink: 0.3, role: 6, k: g, x: (g - 3) * w * 0.16, radius: 0.7, fine: true });
            things.push({ kind: "box", w: w * 1.12, h: U * 0.13, d: U * 0.06, ink: 0.8, role: 2, y: -U * 0.47, z: U * 0.12, marks: [[0.5, 0.2, -1, 0.1, -0.35], [0.5, 0.85, -1, 0.1, -0.35], [0.5, 0.5, 0.7, 0.7, 2.95, 1], [0.5, 0.5, 0.4, 0.4, -0.5, 0, 45]].concat(dots(8, 0.52, 0.2, -0.5, 0.06)) });
            for (var q = 0; q < 9; q++)
                things.push({ kind: "disc", w: w * 1.12 / 9, h: U * 0.13, ink: 0.8, role: 2, x: (q - 4) * w * 1.12 / 9, y: -U * 0.405, z: U * 0.155 }, { kind: "disc", w: U * 0.045, h: U * 0.045, ink: 0.25, role: 3, k: q, x: (q - 4) * w * 0.12, y: U * 0.4, z: U * 0.195, fine: true });
            [-1, 1].forEach(function (side) { for (var k = 0; k < 6; k++) things.push({ kind: "panel", w: w * 0.1, h: U * 0.84, ink: k % 2 ? 0.55 : 0.72, role: 4, k: k, side: side, radius: 0 }); });
            return { things: things, w: w };
        },
        frame: function (c, s, now, drift) {
            var U = c.U, u = share(c, now), open = soft((now + 0.75) / 0.75);
            return {
                look: { yaw: c.side * (19 - 36 * u), pitch: -7 + 5 * Math.sin(u * 4), zoom: 0.94 + 0.12 * u },
                poses: s.things.map(function (it) {
                    if (it.role === 2)
                        return { m: M(it.x || 0, it.y, it.z) };
                    if (it.role === 3)
                        return { m: M(it.x, it.y, it.z), ink: (it.k + Math.floor(drift * 2.4)) % 3 ? 0.15 : 0.95 };
                    // They nod along.
                    if (it.role > 4)
                        return { m: M(it.x + U * 0.02 * Math.sin(it.k * 5), U * (it.role === 5 ? 0.315 : 0.45) + U * 0.012 * Math.sin(drift * 3.4 + it.k * 1.9) + U * 0.02 * Math.sin(it.k * 3), U * 0.62) };
                    if (it.role === 4) {
                        // Pleated: the folds draw together at the side.
                        var step = s.w * (0.094 - 0.068 * open);
                        return { m: chain(M(it.side * (s.w * 0.55 - step * (it.k + 0.5)), -U * 0.04, U * 0.07), Y((it.k % 2 ? 1 : -1) * (12 + 34 * open)), wide(1 - 0.62 * open, 1)) };
                    }
                    var age = since(c, now, it.i, 0.3), gone = past(c, now, it.i, 0.42, 0.36);
                    if (age <= 0 || gone >= 1)
                        return null;
                    var y = -U * 0.02 - (1 - spring(age, 0.9, 6.5)) * U * 1.05 - into(gone) * U * 1.1, a = 3 * Math.sin(drift * 1.6 + it.i) + 7 * swing(age - 0.2, 0.9, 1.8);
                    var wire = chain(M(0, y - U, -U * (0.16 + 0.12 * (it.i % 2))), Z(a), M(0, U, 0));
                    return { m: it.role === 0 ? wire : chain(wire, M(it.x, -it.tall / 2 - U * 0.6, 0)) };
                })
            };
        }
    },

    // An escalator brings the words down.
    escalator: {
        gather: 0.75,
        face: "heavy",
        build: function (c) {
            var h = c.U * 0.3, w = c.W * 0.62, things = [];
            each(c, function (i) { things.push({ kind: "box", w: Math.min(w * 0.96, sized(c, i, w * 0.74, h * 0.5) * c.em[i] + h * 0.4), h: h * 0.84, d: h * 0.16, word: i, size: sized(c, i, w * 0.74, h * 0.5), ink: 1, i: i, role: 0, inner: true, marks: bolts(0.06, -0.6, 0.035, 0.12) }); });
            for (var k = -1; k < c.n + 3; k++)
                things.push({ kind: "box", w: w, h: h * 0.9, d: h * 1.18, ink: 0.4, i: k, role: 1, marks: ups(22, 0.5, 0.03, 0.86, -0.4, 0.03), tops: ups(22, 0.5, 0.025, 1, -0.4, 0.03) }, { kind: "panel", w: w * 0.96, h: h * 0.05, ink: 0.85, i: k, role: 2, over: 20, radius: 0 });
            things.push({ kind: "box", w: w * 1.16, h: h * 1.6, d: h * 1.5, ink: 0.6, role: 3, tops: ups(24, 0.09, 0.02, 0.14, -0.7, 0.04).concat([[0.5, 0.2, -0.94, 0.015, -0.5], [0.5, 0.55, 0.5, 0.05, -0.3, 1], [0.5, 0.75, 0.3, 0.05, -0.3, 1]]) });
            [-1, 1].forEach(function (side) { things.push({ kind: "box", w: c.U, h: h * 0.7, d: h * 0.05, ink: 0.24, role: 4, side: side, marks: ups(6, 0.5, 0.02, 1, 0.45, 0.08).concat([[0.5, 0.93, -1, 0.06, 0.35]]) }, { kind: "box", w: c.U, h: h * 0.1, d: h * 0.13, ink: 0.9, role: 5, side: side }, { kind: "box", w: h * 1.5, h: h * 0.1, d: h * 0.13, ink: 0.9, role: 6, side: side, up: 0.8 }, { kind: "box", w: h * 1.5, h: h * 0.7, d: h * 0.05, ink: 0.24, role: 6, side: side, up: 0.4 }); });
            return { things: things, h: h, w: w };
        },
        frame: function (c, s, now, drift) {
            var h = s.h, go = count(c, now, 0.7, 0.5), u = share(c, now), rise = h * 0.9, deep = h * 1.2, floor = h * 0.72;
            // Flat at the foot, and then into the ground under the plate.
            function step(off) { return { y: floor - Math.max(0, off) * rise + (off < 0 ? hold(-off * 4) * h * 0.06 : 0), z: -off * deep }; }
            var a = step(-0.12), b = step(5);
            return {
                look: { y: -h * 0.16, z: 0, yaw: c.side * (25 - 46 * u), pitch: -11 + 5 * Math.sin(u * 4), zoom: 0.98 },
                poses: s.things.map(function (it) {
                    if (it.role === 3)
                        return { m: M(0, floor + h * 0.8, h * 1.36) };
                    if (it.role === 4 || it.role === 5) {
                        var up = it.role === 4 ? -h * 0.4 : -h * 0.8, x = it.side * s.w * 0.54;
                        return { m: rod(spot(x, a.y + up, a.z), spot(x, b.y + up, b.z), c.U) };
                    }
                    if (it.role === 6)
                        return { m: rod(spot(it.side * s.w * 0.54, a.y - h * it.up, a.z), spot(it.side * s.w * 0.54, floor - h * it.up, h * 1.5), h * 1.5) };
                    var off = it.i - go, p = step(off), fog = hold((off - 2.4) / 1.6);
                    if (off > 4.2)
                        return null;
                    if (it.role > 0)
                        return off < (it.role === 1 ? -0.62 : -0.1) ? null : { m: it.role === 1 ? M(0, p.y + h * 0.45, p.z) : M(0, p.y + h * 0.05, p.z + h * 0.6), fog: fog };
                    // Down at the bottom it steps off to the side.
                    var off_ = Math.max(0, -off - 0.04);
                    if (off_ > 0.96)
                        return null;
                    return { m: chain(M(c.side * -Math.pow(off_, 1.5) * c.W * 1.7, p.y - h * 0.42 - Math.abs(Math.sin(off_ * 9)) * h * 0.1, h * 1.9 * soft(off_ * 5)), Z(4 * swing(since(c, now, it.i), 2, 5))), fog: fog };
                })
            };
        }
    },

    // A little plane tows the line across the sky.
    banner: {
        gather: 0.6,
        face: "heavy",
        build: function (c) {
            var h = c.U * 0.32, widths = [], sizes = [], things = [], k = c.rtl ? -1 : 1;
            each(c, function (i) { sizes.push(sized(c, i, c.W * 0.5, h * 0.58)); widths.push(sizes[i] * c.em[i] + h * 0.44); });
            var at = row(widths, h * 0.36).map(function (x) { return x * k; });
            each(c, function (i) {
                things.push({ kind: "panel", w: widths[i], h: h, word: i, size: sizes[i], ink: i % 2 ? 0.86 : 1, i: i, role: 0, inner: true, radius: 0, marks: [[0.5, 0.02, -1, 0.04, -0.3], [0.5, 0.98, -1, 0.04, -0.3]].concat(dots(2, 0.12, 0.05, -0.8, 0.02), dots(2, 0.88, 0.05, -0.8, 0.02)) });
                [-1, 1].forEach(function (side) { things.push({ kind: "panel", w: h, h: Math.max(2, h * 0.018), ink: 0.8, i: i, role: 1, side: side, radius: 0 }); });
            });
            // The plane itself, its nose to the left.
            function part(kind, w, tall, d, x, y, z, ink, more) { things.push(Object.assign({ kind: kind, w: w * h, h: tall * h, d: d * h, x: x * h * k, y: y * h, z: z * h, ink: ink, role: 2 }, more)); }
            part("box", 1.15, 0.3, 0.3, 0, 0, 0, 1, { marks: [[0.5, 0.72, -1, 0.12, -0.6], [0.5, 0.9, -1, 0.04, -0.4]].concat(dots(4, 0.36, 0.26, -0.75, 0.5, 0.9)) });
            part("box", 0.2, 0.22, 0.22, -0.68, 0, 0, 0.7);
            part("box", 0.4, 0.16, 0.22, -0.12, -0.235, 0, 0.45);
            [-1, 1].forEach(function (side) { part("box", 0.36, 0.045, 0.85, -0.14, 0.06, side * 0.58, 0.8); part("box", 0.2, 0.035, 0.32, 0.47, -0.05, side * 0.315, 0.8); part("disc", 0.17, 0.17, 0, -0.22, 0.27, side * 0.2, 0.9, { spoke: true }); });
            part("box", 0.22, 0.32, 0.04, 0.46, -0.315, 0, 0.8, { marks: [[0.5, 0.4, 0.5, 0.5, -0.75, 1], [0.5, 0.4, 0.26, 0.26, 0.9, 1]] });
            [-1, 1].forEach(function (side) { part("box", 0.03, 0.2, 0.03, -0.22, 0.17, side * 0.2, 0.6, { fine: true }); });
            part("disc", 0.15, 0.16, 0, -0.12, -0.36, 0, 0.9, { fine: true });
            things.push({ kind: "panel", w: h * 0.94, h: h * 0.07, ink: 0.55, role: 3, radius: 0.5 });
            for (var q = 0; q < 7; q++)
                things.push({ kind: "panel", w: c.W * (0.14 + 0.16 * rnd(q, 31)), h: c.U * (0.035 + 0.03 * rnd(q, 32)), ink: 0.14, role: 4, q: q, radius: 1, fine: true, marks: [[0.3, 0.1, 1.5, 1.5, 2.14, 1], [0.52, -0.2, 2.1, 2.1, 2.14, 1], [0.72, 0.15, 1.4, 1.4, 2.14, 1]] });
            return { things: things, h: h, at: at, widths: widths, k: k };
        },
        frame: function (c, s, now, drift) {
            var h = s.h, k = s.k, u = share(c, now), x = steps(c, now, function (i) { return s.at[i]; }, 0.7);
            var shift = c.W * 1.5 * (1 - out((now + 0.5) / 0.85)) * k - k * c.W * 4 * into((now - c.end + 0.35) / 0.9);
            // It all follows the way the plane took, more so further back.
            function wave(p) { return h * (0.05 + 0.035 * Math.min(4, Math.max(0, p * k / h * 0.25))) * Math.sin(p / h * 0.85 * k - drift * 2.6); }
            function flag(i) {
                var half = s.widths[i] / 2, l = wave(s.at[i] - half), r = wave(s.at[i] + half);
                return chain(M(s.at[i], (l + r) / 2, 0), Z(Math.atan2(r - l, 2 * half) * 57.3), X(9 * Math.sin(drift * 2.1 + i * 1.7) + 22 * swing(since(c, now, i, 0.05), 1.5, 3)));
            }
            var nose = -k * h * 1.75, tip = 3 * Math.sin(drift * 1.7), plane = chain(M(nose, wave(nose) - h * 0.05, 0), Z(tip), X(8 * Math.sin(drift * 1.1)));
            var move = M(shift, 0, 0);
            return {
                look: { x: x, yaw: c.side * (22 - 40 * u), pitch: -7 + 13 * Math.sin(u * 3.3), roll: 2.5 * Math.sin(drift * 0.8), zoom: 0.98 },
                poses: s.things.map(function (it) {
                    if (it.role === 4) {
                        var span = c.W * 2.6, at_ = ((rnd(it.q, 33) * span + drift * c.W * 0.35 * k - x) % span + span) % span - span / 2;
                        return { m: M(x + at_, (rnd(it.q, 34) - 0.5) * c.H * 1.3, -c.W * 0.5) };
                    }
                    if (it.role === 2)
                        return { m: chain(move, plane, M(it.x, it.y, it.z)) };
                    if (it.role === 3)
                        return { m: chain(move, plane, M(-0.8 * h * k, 0, 0), Y(90), Z(drift * 1100)) };
                    if (it.role === 0)
                        return { m: chain(move, flag(it.i)) };
                    // Two lines, from edge to edge, the first pair from the tail.
                    var own = carried(flag(it.i), -k * s.widths[it.i] / 2, it.side * h * 0.44, 0);
                    var from = it.i === 0 ? carried(plane, 0.57 * h * k, 0, 0) : carried(flag(it.i - 1), k * s.widths[it.i - 1] / 2, it.side * h * 0.44, 0);
                    return { m: chain(move, rod(from, own, h)) };
                })
            };
        }
    },

    // Words pop up out of a toaster.
    toaster: {
        gather: 0.75,
        face: "plain",
        build: function (c) {
            var U = c.U, w = c.W * 0.62, things = [];
            each(c, function (i) { var size = sized(c, i, w * 0.72, U * 0.2); things.push({ kind: "panel", w: Math.max(U * 0.44, size * c.em[i] + U * 0.14), h: U * 0.42, word: i, size: size, ink: i % 2 ? 0.12 : 0.2, edge: true, inner: true, i: i, role: 0, radius: 0.16, marks: [[0.08, 0.2, 0.03, 0.03, 0.35, 1], [0.13, 0.86, 0.04, 0.03, 0.35, 1], [0.9, 0.14, 0.03, 0.04, 0.35, 1], [0.93, 0.78, 0.035, 0.03, 0.35, 1], [0.5, 0.1, 0.03, 0.02, 0.35, 1], [0.36, 0.91, 0.02, 0.02, 0.35, 1]] }); });
            // Two halves, with the slot between them.
            [1, -1].forEach(function (side) { things.push({ kind: "box", w: w, h: U * 0.34, d: U * 0.13, ink: 1, role: 1, y: U * 0.33, z: side * U * 0.085, marks: [[0.4, 0.2, -0.7, 0.05, -0.14, 1], [0.4, 0.3, -0.7, 0.02, -0.14, 1], [0.5, 0.95, -1, 0.05, -0.4], [0.12, 0.62, 0.42, 0.2, -0.75, 0.4], [0.12, 0.62, 0.3, 0.03, 0.9, 1]].concat(ups(7, 0.68, 0.03, 0.26, -0.55, 0.3, 0.56, 1), dots(9, 0.6, 0.02, -0.6, 0.775, 0.785)), tops: [[0.5, 0.5, -0.9, 0.1, -0.3, 1]] }); });
            [-1, 1].forEach(function (side) { things.push({ kind: "box", w: U * 0.05, h: U * 0.34, d: U * 0.3, ink: 0.8, role: 1, x: side * (w / 2 + U * 0.026), y: U * 0.33 }, { kind: "box", w: U * 0.08, h: U * 0.04, d: U * 0.22, ink: 0.6, role: 1, x: side * w * 0.38, y: U * 0.522 }); });
            things.push({ kind: "box", w: U * 0.08, h: U * 0.035, d: U * 0.09, ink: 0.55, role: 2, x: w / 2 + U * 0.095 }, { kind: "disc", w: U * 0.1, h: U * 0.1, ink: 0.1, role: 3, x: w * 0.36, y: U * 0.36, z: U * 0.153, spoke: true, over: 40 });
            for (var q = 0; q < 8; q++)
                things.push({ kind: "disc", w: U * 0.014, h: U * 0.014, ink: 0.8, role: 4, k: q, fine: true });
            things.push({ kind: "panel", w: w * 1.7, h: U * 0.9, ink: 0.12, role: 5, under: true, radius: 0, marks: planks(7, 0.16, 0.05).concat(ups(12, 0.5, 0.05, 1, 0.16)) });
            // A jar with a label and the butter beside it.
            var jx = c.side * (w / 2 + U * 0.32);
            things.push({ kind: "box", w: U * 0.18, h: U * 0.2, d: U * 0.16, ink: 0.6, role: 9, x: jx, y: U * 0.44, z: -U * 0.1, marks: [[0.5, 0.55, -0.76, 0.5, 2.96], [0.5, 0.47, 0.3, 0.06, -0.8], [0.5, 0.6, 0.44, 0.04, -0.5]], fine: true }, { kind: "box", w: U * 0.2, h: U * 0.05, d: U * 0.18, ink: 0.95, role: 9, x: jx, y: U * 0.315, z: -U * 0.1, marks: ups(9, 0.5, 0.06, 0.8, -0.35), fine: true },
                { kind: "box", w: U * 0.3, h: U * 0.02, d: U * 0.2, ink: 0.75, role: 9, x: jx * 0.98, y: U * 0.53, z: U * 0.24, fine: true }, { kind: "box", w: U * 0.18, h: U * 0.07, d: U * 0.11, ink: 1, role: 9, x: jx * 0.98, y: U * 0.485, z: U * 0.24, tops: [[0.8, 0.5, 0.04, 1, -0.4]], fine: true });
            return { things: things, w: w };
        },
        frame: function (c, s, now, drift) {
            var U = c.U, u = share(c, now), jump = 0, last = 9, down = 0;
            for (var i = 0; i < c.n; i++) {
                var a = since(c, now, i, 0.08);
                jump += swing(a, 3, 8);
                if (a >= 0)
                    last = a;
                down = Math.max(down, a < 0 ? soft((a + 0.5) / 0.3) : 1 - out(a / 0.1));
            }
            var body = chain(M(0, -Math.abs(jump) * U * 0.05, 0), M(0, U * 0.54, 0), Z(jump * 3 * c.side), M(0, -U * 0.54, 0));
            return {
                look: { y: U * 0.06, yaw: c.side * (25 - 46 * u), pitch: -15 + 6 * Math.sin(u * 4), zoom: 0.98 },
                poses: s.things.map(function (it) {
                    if (it.role === 5)
                        return { m: chain(M(0, U * 0.545, 0), X(90)) };
                    if (it.role === 9)
                        return { m: put(it) };
                    if (it.role === 1 || it.role === 3)
                        return { m: chain(body, M(it.x || 0, it.y, it.z || 0)), };
                    if (it.role === 2)
                        return { m: chain(body, M(it.x, U * (0.24 + 0.18 * down), 0)) };
                    if (it.role === 4) {
                        var side = it.k % 2 ? 1 : -1, v = 0.5 + 0.7 * rnd(it.k, 41);
                        return last > 0.7 ? null : { m: M(side * U * (0.1 + 0.6 * v * last), U * (0.14 - 1.5 * v * last + 2.8 * last * last), U * 0.02) };
                    }
                    var age = since(c, now, it.i, 0.08), off = it.i + 1 < c.n ? Math.max(0, now - c.t[it.i + 1] + 0.3) : 0;
                    if (age <= 0 || off > 0.62)
                        return null;
                    // Up over the slot and back into it; the next one sends it flying.
                    var y = U * (0.34 - 0.36 * spring(age, 1.5, 4.6)) - U * (5.4 * off * off + 0.6 * off);
                    return { m: chain(M(c.side * off * off * U * 0.8, y, 0), Z(c.side * off * off * 190 + 1.5 * Math.sin(drift * 2)), X(off * 120)) };
                })
            };
        }
    },

    // A shelf of books: the one that is sung slides out and turns its cover round.
    shelf: {
        gather: 0.85,
        face: "serifBold",
        build: function (c) {
            var U = c.U, bw = U * 0.7, bh = U * 0.5, things = [], at = [], x = 0, inks = [0.3, 0.75, 0.5, 0.9, 0.2, 0.6];
            function book(k, i) {
                var thick = i === undefined ? U * (0.07 + 0.07 * rnd(k, 11)) : U * 0.13, tall = i === undefined ? U * (0.36 + 0.13 * rnd(k, 12)) : bh, deep = i === undefined ? U * 0.44 : bw;
                var it = { kind: "box", w: deep, h: tall, d: thick, ink: i === undefined ? inks[k % 6] : 1, edge: true, x: x + thick / 2, y: bh / 2 - tall / 2, role: i === undefined ? 1 : 0 };
                // The spines: bands, a title, and the publisher's mark.
                var kind_ = k % 4, tone = it.ink > 0.55 ? -0.7 : 0.8;
                if (i === undefined)
                    it.flanks = kind_ === 0 ? [[0.5, 0.1, -1, 0.02, tone], [0.5, 0.14, -1, 0.01, tone], [0.5, 0.86, -1, 0.02, tone], [0.5, 0.45, -0.3, 0.4, tone, 0.3]]
                        : kind_ === 1 ? [[0.5, 0.28, -0.7, 0.24, tone, 0.2], [0.5, 0.88, 0.07, 0.07, tone, 1]] : kind_ === 2 ? [[0.5, 0.2, -1, 0.05, tone], [0.5, 0.5, -1, 0.05, tone], [0.5, 0.8, -1, 0.05, tone]]
                        : [[0.35, 0.42, -0.16, 0.6, tone, 0.5], [0.68, 0.36, -0.12, 0.4, tone, 0.5], [0.5, 0.9, -1, 0.015, tone]];
                if (i !== undefined) {
                    Object.assign(it, { word: i, i: i, size: sized(c, i, bw * 0.82, bh * 0.34), inner: true, marks: [[0.5, 0.17, -0.3, 0.012, -0.7], [0.5, 0.17, 0.05, 0.05, -0.8, 0, 45], [0.5, 0.85, -0.3, 0.012, -0.7], [0.5, 0.85, 0.05, 0.05, -0.8, 0, 45], [0.02, 0.5, 0.015, 1, -0.3]] });
                    at.push(it.x);
                }
                x += thick + U * 0.006;
                things.push(it);
            }
            var k = 0;
            for (; k < 5; k++)
                book(k);
            each(c, function (i) { book(0, i); for (var q = 0; q < 3; q++) book(k++); });
            for (var q = 0; q < 3; q++)
                book(k++);
            [bh / 2 + U * 0.018, -bh / 2 - U * 0.1].forEach(function (y) { things.push({ kind: "box", w: x + U * 0.1, h: U * 0.034, d: U * 0.78, ink: 0.6, role: 2, x: x / 2, y: y }); });
            [-1, 1].forEach(function (side) { things.push({ kind: "box", w: U * 0.036, h: bh + U * 0.15, d: U * 0.78, ink: 0.7, role: 2, x: x / 2 + side * (x / 2 + U * 0.07), y: -U * 0.042 }); });
            // On top of it a plant, a clock and a bird.
            var ledge = -bh / 2 - U * 0.117, px = at[0] - U * 0.42;
            function ornament(kind, w, h, d, ox, oy, ink, more) { things.push(Object.assign({ kind: kind, w: U * w, h: U * h, d: U * d, x: px + U * ox, y: ledge + U * oy, z: -U * 0.1, ink: ink, role: 9, fine: true }, more)); }
            ornament("box", 0.13, 0.09, 0.13, 0, -0.045, 0.75, { marks: [[0.5, 0.12, -1, 0.2, -0.3]] });
            [-50, -18, 16, 48].forEach(function (a, n) { ornament("panel", 0.045, 0.16, 0, 0.09 * Math.sin(a / 57), -0.09 - 0.07 * Math.cos(a / 57), n % 2 ? 0.9 : 0.6, { rz: a, radius: 1, z: -U * 0.1 + n, marks: [[0.5, 0.5, 0.02, 0.8, -0.4]] }); });
            px = at[at.length - 1] + U * 0.36;
            ornament("disc", 0.17, 0.17, 0, 0, -0.1, 0.95, { edge: true, marks: [[0.5, 0.5, 0.84, 0.84, -0.12, 1], [0.5, 0.34, 0.05, 0.34, -0.9, 1], [0.62, 0.5, 0.28, 0.05, -0.9, 1], [0.5, 0.5, 0.1, 0.1, -0.9, 1]] });
            ornament("box", 0.12, 0.03, 0.06, 0, -0.015, 0.6);
            return { things: things, at: at, bw: bw };
        },
        frame: function (c, s, now, drift) {
            var u = share(c, now), U = c.U;
            return {
                look: { x: steps(c, now, function (i) { return s.at[i]; }, 0.7), y: -U * 0.02, z: U * 0.2, yaw: c.side * (15 - 28 * u), pitch: -7 + 5 * Math.sin(u * 4), zoom: 0.92 },
                poses: s.things.map(function (it) {
                    if (it.role === 2)
                        return { m: M(it.x, it.y, -U * 0.36) };
                    if (it.role === 9)
                        return { m: put(it) };
                    if (it.role === 1)
                        return { m: chain(M(it.x, it.y, -it.w / 2 - U * 0.02), Y(90)) };
                    // Straight out as far as it is deep, and only then round.
                    var here = hold(since(c, now, it.i, 0.5) / 0.52) - hold(past(c, now, it.i, 0.36, 0.4));
                    var pull = soft(here / 0.62), turn = soft((here - 0.4) / 0.6);
                    return { m: chain(M(it.x, -U * 0.03 * pull, -s.bw / 2 + s.bw * 1.12 * pull), Y(90 * (1 - turn) + 4 * Math.sin(drift * 1.3) * turn)) };
                })
            };
        }
    },

    // Washing on a line, pulled along a sheet at a time.
    laundry: {
        gather: 0.6,
        face: "serifBold",
        build: function (c) {
            var h = c.U * 0.42, widths = [], sizes = [], things = [], thin = Math.max(2, h * 0.014);
            each(c, function (i) { sizes.push(sized(c, i, c.W * 0.5, h * 0.44)); widths.push(sizes[i] * c.em[i] + h * 0.36); });
            var at = row(widths, h * 0.42);
            each(c, function (i) {
                things.push({ kind: "panel", w: widths[i], h: h, word: i, size: sizes[i], ink: i % 3 === 1 ? 0.1 : 1, edge: true, i: i, role: 0, radius: 0, marks: [[0.5, 0.05, -1, 0.012, i % 3 === 1 ? 0.5 : -0.4], [0.5, 0.95, -1, 0.012, i % 3 === 1 ? 0.5 : -0.4], [0.5, 0.91, -1, 0.012, i % 3 === 1 ? 0.35 : -0.25], [0.93, 0.84, 0.05, 0.05, i % 3 === 1 ? 0.5 : -0.4]].concat(ups(4, 0.5, 0.02, 0.9, i % 3 === 1 ? 0.06 : -0.07, 0.18)) });
                [-1, 1].forEach(function (side) { things.push({ kind: "box", w: h * 0.04, h: h * 0.14, d: h * 0.05, ink: 0.6, i: i, role: 1, side: side, over: 40 }); });
                things.push({ kind: "panel", w: h, h: thin, ink: 0.85, i: i, role: 2, radius: 0 });
            });
            for (var k = 0; k <= c.n; k++)
                things.push({ kind: "panel", w: h, h: thin, ink: 0.85, i: k, role: 3, radius: 0 });
            var from = at[0] - widths[0] / 2 - h * 0.5, to = at[c.n - 1] + widths[c.n - 1] / 2 + h * 0.5;
            [from, to].forEach(function (x) { things.push({ kind: "box", w: h * 0.09, h: h * 3.2, d: h * 0.09, ink: 0.6, role: 4, x: x, y: h * 1.5, marks: [[0.5, 0.08, -1, 0.012, -0.6], [0.5, 0.1, -1, 0.012, -0.6], [0.5, 0.3, -0.3, 0.3, -0.18, 1]] }, { kind: "box", w: h * 0.62, h: h * 0.08, d: h * 0.08, ink: 0.6, role: 4, x: x, y: -h * 0.03 - h * 0.12 }); });
            // Someone is sitting on the post, and roofs go by far behind.
            things = things.concat(bird(c.U, from, -h * 0.74, 0, 1), bird(c.U, to, -h * 0.74, 0, -1));
            for (var g = 0; g < 7; g++)
                things.push({ kind: "panel", w: c.W * (0.26 + 0.14 * rnd(g, 51)), h: c.U * 0.9, ink: 0.1 + 0.04 * (g % 2), role: 5, q: g, radius: 0, under: true, fine: true, y: c.U * (0.66 + 0.14 * rnd(g, 52)), marks: [[0.22, 0.13, 0.05, 0.08, 0.34], [0.36, 0.13, 0.05, 0.08, 0.34], [0.7, 0.13, 0.05, 0.08, g % 3 ? 0.12 : 0.5], [0.78, -0.04, 0.07, 0.12, 2.12]] });
            return { things: things, h: h, at: at, widths: widths, from: from, to: to };
        },
        frame: function (c, s, now, drift) {
            var h = s.h, u = share(c, now), top = -h * 0.55, come = c.side * c.W * 1.3 * (1 - out((now + 0.6) / 0.85));
            function sag(i) { return top + h * (0.03 * Math.sin(drift * 1.5 + i * 1.3) + 0.09 * swing(since(c, now, i, 0.05), 1.8, 4)); }
            return {
                look: { x: steps(c, now, function (i) { return s.at[i]; }, 0.75), y: -h * 0.02, yaw: c.side * (25 - 46 * u), pitch: 5 - 12 * u, roll: c.side * 1.5 * Math.sin(drift * 0.7), zoom: 1 },
                poses: s.things.map(function (it) {
                    if (it.role === 5)
                        return { m: M((it.q - 3) * c.W * 0.5 + steps(c, now, function (i) { return s.at[i]; }, 0.75) * 0.8 + come * 0.4, it.y, -c.W * 0.6) };
                    if (it.role === 9)
                        return { m: put(it, M(come, top, 0), drift) };
                    if (it.role === 4)
                        return { m: M(it.x + come, top + it.y, 0) };
                    if (it.role === 3) {
                        // From sheet to sheet, and to the posts.
                        var a = it.i === 0 ? spot(s.from, top) : spot(s.at[it.i - 1] + s.widths[it.i - 1] / 2, sag(it.i - 1)), b = it.i === c.n ? spot(s.to, top) : spot(s.at[it.i] - s.widths[it.i] / 2, sag(it.i));
                        return { m: chain(M(come, 0, 0), rod(a, b, h)) };
                    }
                    var y = sag(it.i), half = s.widths[it.i] / 2;
                    if (it.role === 2)
                        return { m: chain(M(come, 0, 0), rod(spot(s.at[it.i] - half, y), spot(s.at[it.i] + half, y), h)) };
                    var blow = 11 + 9 * Math.sin(drift * 1.9 + it.i * 1.4) + 5 * Math.sin(drift * 3.3 + it.i) + 34 * swing(since(c, now, it.i, 0.12), 0.9, 1.9), line = chain(M(s.at[it.i] + come, y, 0), X(blow));
                    return { m: it.role === 0 ? chain(line, M(0, h / 2, 0)) : chain(line, M(it.side * half * 0.86, h * 0.02, h * 0.01)) };
                })
            };
        }
    },

    // A row of boxes, and out of each a word on a spring.
    jackbox: {
        gather: 0.75,
        face: "heavy",
        build: function (c) {
            var b = c.U * 0.3, things = [];
            each(c, function (i) {
                var size = sized(c, i, c.W * 0.5, c.U * 0.2);
                things.push({ kind: "box", w: b, h: b * 0.9, d: b, ink: i % 2 ? 0.7 : 0.9, stripes: 5, i: i, role: 1 }, { kind: "box", w: b * 1.06, h: b * 0.09, d: b * 1.06, ink: 0.55, i: i, role: 2, tops: [[0.5, 0.5, 0.5, 0.5, 0.22, 0, 45], [0.5, 0.5, 0.5, 0.5, 0.22]], marks: [[0.5, 0.5, 0.9, 0.7, 0.9, 0.3]] });
                for (var k = 0; k < 6; k++)
                    things.push({ kind: "panel", w: b * 0.5, h: b * 0.035, ink: 0.75, i: i, role: 3, k: k, radius: 0 });
                things.push({ kind: "box", w: size * c.em[i] + c.U * 0.12, h: c.U * (c.rows[i] > 1 ? 0.38 : 0.28), d: c.U * 0.07, word: i, size: size, ink: 1, i: i, role: 0, inner: true, marks: bolts(0.06, -0.6, 0.05, 0.14) });
                // A cap with a bobble on, and a knob for the crank.
                [[0.34, 0.12, 0], [0.24, 0.12, 0.12], [0.13, 0.12, 0.24]].forEach(function (one, n) { things.push({ kind: "box", w: b * one[0], h: b * one[1], d: b * 0.16, ink: n % 2 ? 0.45 : 0.85, i: i, role: 7, y: -b * (one[2] + 0.06), on_: i, fine: true }); });
                things.push({ kind: "disc", w: b * 0.17, h: b * 0.17, ink: 1, i: i, role: 7, y: -b * 0.42, fine: true }, { kind: "disc", w: b * 0.12, h: b * 0.12, ink: 1, i: i, role: 8, fine: true });
                things.push({ kind: "box", w: b * 0.2, h: b * 0.05, d: b * 0.05, ink: 0.6, i: i, role: 4 }, { kind: "box", w: b * 0.05, h: b * 0.24, d: b * 0.05, ink: 0.6, i: i, role: 5 });
            });
            for (var f = 0; f < 10; f++)
                things.push({ kind: "panel", w: c.U * 0.026, h: c.U * 0.018, ink: f % 2 ? 0.6 : 1, role: 9, k: f, radius: 0, fine: true });
            things.push({ kind: "panel", w: c.W * (c.n + 2), h: c.U * 1.1, ink: 0.1, role: 6, under: true, radius: 0 });
            return { things: things, b: b, D: c.W * 0.7 };
        },
        frame: function (c, s, now, drift) {
            var b = s.b, U = c.U, go = count(c, now, 0.6), u = share(c, now), floor = U * 0.45, lid = floor - b * 0.9;
            var live = 0;
            while (live + 1 < c.n && since(c, now, live + 1, 0.1) > 0)
                live++;
            var out_ = since(c, now, live, 0.1);
            return {
                look: { x: go * s.D, y: -U * 0.02, yaw: c.side * (26 - 46 * u), pitch: -13 + 5 * Math.sin(u * 4), zoom: 0.92 },
                poses: s.things.map(function (it) {
                    if (it.role === 6)
                        return { m: chain(M(go * s.D, floor + 1, 0), X(90)) };
                    // Bits of paper fly out with it.
                    if (it.role === 9) {
                        if (out_ <= 0 || out_ > 1.3)
                            return null;
                        var fx = (rnd(it.k, live + 5) - 0.5) * 2, fy = 0.8 + 0.7 * rnd(it.k, live + 9);
                        return { m: chain(M(live * s.D + fx * U * 0.75 * out(out_ / 0.9), lid - fy * U * 1.5 * out_ + U * 1.7 * out_ * out_, U * 0.12 * fx), Z(out_ * 300 * fx), X(out_ * 420)), a: hold((1.3 - out_) * 3) };
                    }
                    if (Math.abs(it.i - go) > 1.7)
                        return null;
                    var x = it.i * s.D, age = since(c, now, it.i, 0.1), up = age <= 0 ? 0 : spring(age, 1.7, 3.4), wind = hold(1 + age / 0.6);
                    // It shakes before it goes off.
                    var shiver = age < 0 ? wind * Math.sin(now * 60) * b * 0.012 : 0, back = -b * 0.16;
                    if (it.role === 1)
                        return { m: M(x + shiver, floor - b * 0.45, 0) };
                    if (it.role === 2)
                        return { m: chain(M(x + shiver, lid, -b * 0.53), X(age <= 0 ? wind * 3 * Math.abs(Math.sin(now * 30)) : 112 * Math.min(1.08, spring(age, 2.2, 7))), M(0, -b * 0.045, b * 0.53)) };
                    if (it.role === 8)
                        return { m: chain(M(x + shiver + b * 0.6, floor - b * 0.45, 0), X(age < 0 ? now * 500 : 0), M(b * 0.17, b * 0.22, 0)) };
                    if (it.role > 3 && it.role < 7) {
                        var crank = chain(M(x + shiver + b * 0.6, floor - b * 0.45, 0), X(age < 0 ? now * 500 : 0));
                        return { m: chain(crank, it.role === 4 ? M(0, 0, 0) : M(b * 0.1, b * 0.1, 0)) };
                    }
                    if (up <= 0.03)
                        return null;
                    var tall = U * 0.22 * up, lean = 9 * swing(age, 1.1, 1.5) + 3 * Math.sin(drift * 2.1 + it.i), arm = chain(M(x, lid, back), Z(lean));
                    if (it.role === 3)
                        return { m: chain(arm, rod(spot((it.k % 2 ? 1 : -1) * b * 0.2, -tall * it.k / 6), spot((it.k % 2 ? -1 : 1) * b * 0.2, -tall * (it.k + 1) / 6), b * 0.5)) };
                    var head = chain(arm, M(0, -tall, 0), Z(-lean * 0.4), S(0.25 + 0.75 * Math.min(1.1, up)));
                    if (it.role === 7)
                        return { m: chain(head, M(0, -U * (c.rows[it.i] > 1 ? 0.38 : 0.28), 0), Z(lean * 0.9), M(0, it.y, 0)) };
                    return { m: chain(head, M(0, -it.h / 2, 0)) };
                })
            };
        }
    },

    // A totem: every layer turns until its word faces the front.
    totem: {
        gather: 0.6,
        face: "heavy",
        build: function (c) {
            var h = c.U * 0.23, w = c.W * 0.54, d = w * 0.62, things = [];
            each(c, function (i) { things.push({ kind: "box", w: w, h: h, d: d, word: i, size: sized(c, i, w * 0.64, h * 0.6), ink: i % 2 ? 0.8 : 1, i: i, role: 0, inner: true, marks: [0.085, 0.915].reduce(function (all, x) { return all.concat([[x, 0.44, 0.46, 0.46, -0.85, i % 2 ? 0 : 1, 45], [x, 0.44, 0.24, 0.24, 2.98, 1], [x, 0.44, 0.1, 0.1, -0.95, 1], [x, 0.82, 0.4, 0.06, -0.6]]); }, []), flanks: [[0.3, 0.4, 0.44, 0.44, -0.75, 1], [0.3, 0.4, 0.2, 0.2, 0.95, 1], [0.7, 0.4, 0.44, 0.44, -0.75, 1], [0.7, 0.4, 0.2, 0.2, 0.95, 1], [0.5, 0.82, 1.1, 0.14, -0.75]].concat(ups(5, 0.8, 0.07, 0.1, 0.9, 0.36)) }, { kind: "box", w: d * 0.5, h: h * 0.1, d: d * 0.5, ink: 0.5, i: i, role: 1 }); });
            // A roof, and what it all stands on.
            things.push({ kind: "box", w: w * 0.72, h: h * 0.24, d: d * 0.72, ink: 0.7, role: 2, y: -h * 0.72, marks: ups(13, 0.5, 0.42, 0.42, -0.6, 0.05).map(function (m) { return m.concat(45); }) }, { kind: "box", w: w * 0.4, h: h * 0.24, d: d * 0.4, ink: 0.9, role: 2, y: -h * 0.96, marks: dots(5, 0.5, 0.4, -0.6, 0.12) }, { kind: "box", w: w * 1.2, h: h * 0.2, d: d * 1.3, ink: 0.55, role: 2, y: h * (1.1 * c.n - 0.5), marks: planks(2, -0.4, 0.06).concat(ups(9, 0.25, 0.05, 0.5, -0.4), ups(8, 0.75, 0.05, 0.5, -0.4, 0.1)) });
            // Wings on the topmost.
            [-1, 1].forEach(function (side) { things.push({ kind: "box", w: w * 0.34, h: h * 0.62, d: h * 0.08, ink: 0.75, role: 3, side: side, marks: ups(5, 0.6, 0.05, 0.8, -0.6, 0.16).concat([[0.5, 0.12, -1, 0.1, -0.5]]) }, { kind: "box", w: w * 0.22, h: h * 0.3, d: h * 0.08, ink: 0.55, role: 4, side: side, marks: ups(4, 0.5, 0.08, 0.9, -0.6, 0.16) }); });
            return { things: things, h: h };
        },
        frame: function (c, s, now, drift) {
            var h = s.h, w_ = c.W * 0.54, u = share(c, now), low = c.n > 3 ? 1 : (c.n - 1) / 2, y = steps(c, now, function (i) { return Math.min(Math.max(i, low), Math.max(low, c.n - 1 - low * 0.6)); }, 0.7) * h * 1.1;
            return {
                look: { y: y - h * 0.1, yaw: c.side * (24 - 44 * u), pitch: -10 + 12 * Math.sin(u * 3), zoom: 0.94 },
                poses: s.things.map(function (it) {
                    if (it.role === 2)
                        return { m: M(0, it.y, 0) };
                    if (it.role > 2)
                        return { m: chain(M(it.side * w_ * 0.36, -h * 0.74, 0), Z(it.side * (-14 - 5 * Math.sin(drift * 1.7))), M(it.side * w_ * (it.role === 3 ? 0.17 : 0.13), it.role === 3 ? 0 : h * 0.36, -h * 0.02)) };
                    if (it.role === 1)
                        return { m: M(0, h * (it.i * 1.1 + 0.55), 0) };
                    var way = it.i % 2 ? 1 : -1, age = since(c, now, it.i, 0.3), wait = 118 + 14 * Math.sin(drift * 1.2 + it.i * 2);
                    var a = way * wait * (1 - spring(age, 1.15, 5)) + 3 * Math.sin(drift * 1.1 + it.i) * hold(age);
                    // The layers under it are rubbed along.
                    for (var k = 0; k < c.n; k++)
                        a += k === it.i ? 0 : 7 * (k % 2 ? 1 : -1) * swing(since(c, now, k, 0.2), 1.6, 5) / Math.abs(k - it.i);
                    return { m: chain(M(0, it.i * h * 1.1, 0), Y(a)) };
                })
            };
        }
    },

    // A windmill, a word to every sail.
    windmill: {
        gather: 0.8,
        face: "serifBold",
        build: function (c) {
            var U = c.U, R = c.W * 0.6, things = [];
            for (var k = 0; k < 4; k++)
                things.push({ kind: "box", w: R, h: U * 0.024, d: U * 0.024, ink: 0.6, k: k, role: 1 }, { kind: "panel", w: R * 0.84, h: U * 0.32, ink: k % 2 ? 0.86 : 1, inner: true, k: k, role: 2, radius: 0, marks: planks(5, -0.1, 0.012).concat(ups(9, 0.5, 0.012, 1, -0.1, 0.1), bolts(0.06, -0.6, 0.03, 0.08)) });
            each(c, function (i) { things.push({ kind: "word", word: i, size: sized(c, i, R * 0.72, U * 0.17), tone: 0, i: i, role: 0, over: 60 }); });
            things.push({ kind: "disc", w: U * 0.12, h: U * 0.12, ink: 0.9, role: 3, z: U * 0.03, over: 90, marks: [[0.5, 0.5, 0.6, 0.6, -0.35, 1], [0.5, 0.5, 0.26, 0.26, 0.95, 1]] }, { kind: "box", w: U * 0.07, h: U * 0.07, d: U * 0.2, ink: 0.7, role: 3, z: -U * 0.12 });
            [[0.36, 0.2, 0.0, 0.8], [0.42, 0.42, 0.31, 0.5], [0.5, 0.5, 0.77, 0.42]].forEach(function (one, n) { things.push({ kind: "box", w: U * one[0], h: U * one[1], d: U * one[0], ink: one[3], role: 3, y: U * one[2], z: -U * 0.48, windows: n === 1 ? [2, 2] : undefined, below: 0.2, marks: n === 2 ? [[0.5, 0.62, 0.3, 0.76, -0.7, 0.3], [0.58, 0.64, 0.05, 0.05, 0.9, 1]].concat(planks(6, -0.16, 0.012)) : planks(n ? 7 : 4, -0.2, 0.014), flanks: planks(n ? 7 : 4, -0.2, 0.014) }); });
            // The hills it stands on, and two clouds.
            [[-0.9, 1.5, 0.1], [0.7, 1.9, 0.14]].forEach(function (one) { things.push({ kind: "disc", w: U * one[1] * 1.6, h: U * one[1] * 0.7, ink: one[2], role: 3, x: U * one[0], y: U * 1.02, z: -U * 0.9, under: true, fine: true }); });
            [[-0.95, -0.4], [1.05, -0.2]].forEach(function (one) { things.push({ kind: "panel", w: U * 0.44, h: U * 0.09, ink: 0.16, role: 4, x: U * one[0], y: U * one[1], radius: 1, under: true, fine: true, marks: [[0.35, 0.1, 1.5, 1.5, 2.16, 1], [0.6, -0.1, 1.9, 1.9, 2.16, 1]] }); });
            things.push({ kind: "box", w: U * 0.26, h: U * 0.09, d: U * 0.26, ink: 0.95, role: 3, y: -U * 0.145, z: -U * 0.48 });
            return { things: things, R: R };
        },
        frame: function (c, s, now, drift) {
            var U_ = c.U, go = count(c, now, 0.75), was = steps(c, now - 0.08, function (i) { return i; }, 0.75), u = share(c, now), R = s.R, side = c.side;
            var turn = go * 90 + (go - was) * 24 + 2.5 * Math.sin(drift * 1.4);
            return {
                look: { x: side * R * 0.46, yaw: side * (-18 + 34 * u), pitch: 5 - 10 * u, roll: side * 2 * Math.sin(u * 5), zoom: 0.98 + 0.05 * u },
                poses: s.things.map(function (it) {
                    if (it.role === 3)
                        return { m: M(it.x || 0, it.y || 0, it.z) };
                    if (it.role === 4)
                        return { m: M(it.x + U_ * 0.12 * Math.sin(drift * 0.25 + it.x), it.y, -U_) };
                    var a = ((it.role === 0 ? it.i : it.k) * 90 - turn) * side;
                    if (it.role === 1)
                        return { m: chain(Z(a), M(side * R / 2, 0, -c.U * 0.02)) };
                    if (it.role === 2)
                        return { m: chain(Z(a), M(side * R * 0.57, 0, 0)) };
                    // Only one word is on a sail at a time, changed while it is round the back.
                    var off = Math.abs(it.i - turn / 90);
                    return off > 1.7 ? null : { m: chain(Z(a), M(side * R * 0.57, 0, 1)), text: hold((1.7 - off) * 5) };
                })
            };
        }
    },

    // A pad on an easel; its sheets go over the top one by one.
    flipchart: {
        gather: 0.7,
        face: "serifBold",
        build: function (c) {
            var U = c.U, w = c.W * 0.62, h = U * 0.56, things = [];
            each(c, function (i) { things.push({ kind: "panel", w: w, h: h, word: i, size: sized(c, i, w * 0.84, h * 0.42), ink: i % 2 ? 0.94 : 0.07, edge: true, i: i, role: 0, radius: 0, marks: planks(9, i % 2 ? -0.09 : 0.1, 0.006).concat([[0.06, 0.5, 0.006, 1, i % 2 ? -0.25 : 0.3]], ups(4, 0.93, 0.05, 0.02, i % 2 ? -0.6 : 0.6, 0.82, 0.94), [[0.1, 0.1, 0.09, 0.09, i % 2 ? -0.5 : 0.55, 1], [0.1, 0.1, 0.066, 0.066, i % 2 ? 2.94 : 2.07, 1]], dots(6, 0.022, 0.03, i % 2 ? -0.5 : 0.5, 0.075, 0.925)) }); });
            things.push({ kind: "box", w: w * 1.05, h: h * 1.1, d: U * 0.03, ink: 0.5, role: 1, y: h * 0.52, z: -U * 0.05, marks: [[0.5, 0.02, -1, 0.05, 0.5]].concat(bolts(0.03, 0.9, 0.02, 0.025)) });
            for (var k = 0; k < 6; k++)
                things.push({ kind: "box", w: U * 0.02, h: U * 0.06, d: U * 0.07, ink: 0.85, role: 1, x: (k - 2.5) * w * 0.17, y: -U * 0.002, z: -U * 0.012, over: 70 });
            things.push({ kind: "box", w: w * 0.8, h: U * 0.03, d: U * 0.07, ink: 0.7, role: 1, y: h * 1.1, z: -U * 0.01, marks: [[0.5, 0.2, -1, 0.2, 0.7]] });
            // Pens and a sponge in the tray.
            [-0.26, -0.14, -0.02].forEach(function (x, n) { things.push({ kind: "box", w: w * 0.1, h: U * 0.026, d: U * 0.026, ink: 0.95, role: 1, x: x * w, y: h * 1.1 - U * 0.027, z: U * 0.012, over: 75, fine: true, marks: [[0.16, 0.5, -0.3, 1, [-0.8, -0.5, -0.65][n]], [0.98, 0.5, -0.05, 1, -0.7]] }); });
            things.push({ kind: "box", w: w * 0.12, h: U * 0.045, d: U * 0.04, ink: 0.9, role: 1, x: w * 0.2, y: h * 1.1 - U * 0.037, z: U * 0.008, over: 75, fine: true, marks: [[0.5, 0.8, -1, 0.4, -0.6]] });
            things.push({ kind: "panel", w: c.W * 1.6, h: U * 1.2, ink: 0.1, role: 4, radius: 0, under: true, marks: planks(8, -0.7, 0.012) });
            [-1, 1].forEach(function (side) { things.push({ kind: "box", w: U, h: U * 0.035, d: U * 0.035, ink: 0.6, role: 2, side: side }); });
            things.push({ kind: "box", w: U, h: U * 0.035, d: U * 0.035, ink: 0.45, role: 3 });
            return { things: things, w: w, h: h };
        },
        frame: function (c, s, now, drift) {
            var U = c.U, u = share(c, now), top = -s.h * 0.56, jog = 0;
            for (var i = 1; i < c.n; i++)
                jog += swing(since(c, now, i), 2.6, 6);
            var frame = chain(M(0, top, 0), X(-7 + jog * 1.5));
            return {
                look: { yaw: c.side * (27 - 50 * u), pitch: -8 + 9 * Math.sin(u * 3), y: U * 0.03, zoom: 0.98 + 0.05 * u },
                poses: s.things.map(function (it) {
                    if (it.role === 1)
                        return { m: chain(frame, M(it.x || 0, it.y, it.z)) };
                    if (it.role === 2)
                        return { m: rod(carried(frame, it.side * s.w * 0.34, s.h * 1.05, -U * 0.075), spot(it.side * s.w * 0.44, U * 0.8, U * 0.02), U) };
                    if (it.role === 4)
                        return { m: chain(M(0, U * 0.8, -U * 0.15), X(90)) };
                    if (it.role === 3)
                        return { m: rod(carried(frame, 0, s.h * 0.3, -U * 0.09), spot(0, U * 0.8, -U * 0.5), U) };
                    var over = it.i + 1 < c.n ? hold((now - c.t[it.i + 1] + 0.42) / 0.5) : 0, next = it.i === 0 ? 1 : since(c, now, it.i, 0.44);
                    // Gone once it hangs behind the board.
                    if (over >= 1 || next <= 0)
                        return null;
                    var curl = 2.5 + 2 * Math.sin(drift * 1.5 + it.i) + 338 * soft(over);
                    return { m: chain(frame, M(0, 0, over > 0 ? 3 : 0), X(curl), M(0, s.h / 2 + U * 0.012, 0)) };
                })
            };
        }
    },

    // A post full of signs that swing round to point the way.
    signpost: {
        gather: 0.6,
        face: "plain",
        build: function (c) {
            var U = c.U, h = U * 0.24, things = [];
            each(c, function (i) {
                var size = sized(c, i, c.W * 0.38, h * 0.62), w = size * c.em[i] + h * 1.25, dir = (i % 2 ? -1 : 1) * c.side;
                things.push({ kind: "panel", w: h * 0.707, h: h * 0.707, ink: i % 4 > 1 ? 0.84 : 1, i: i, role: 1, dir: dir, long: w, radius: 0, over: -20 }, { kind: "panel", w: w, h: h, word: i, size: size, ink: i % 4 > 1 ? 0.84 : 1, i: i, role: 0, dir: dir, long: w, radius: 0, marks: [[0.5, 0.07, -0.97, 0.03, -0.5], [0.5, 0.93, -0.97, 0.03, -0.5], [0.46, 0.27, -0.8, 0.012, -0.14], [0.56, 0.74, -0.7, 0.012, -0.14], [dir > 0 ? 0.985 : 0.015, 0.5, 0.2, 0.2, -0.85, 0, 45]] });
                [-1, 1].forEach(function (y) { things.push({ kind: "disc", w: h * 0.09, h: h * 0.09, ink: 0.1, i: i, role: 2, dir: dir, y: y * h * 0.3, over: 60, fine: true }); });
            });
            var tall = (c.n + 3) * h * 1.16;
            things.push({ kind: "box", w: h * 0.26, h: tall, d: h * 0.26, ink: 0.6, role: 3, y: tall / 2 - h * 0.95, marks: ups(3, 0.5, 0.0015, 1, -0.4, 0.25).concat([[0.5, 0.04, -1, 0.012, -0.5]]) }, { kind: "box", w: h * 0.36, h: h * 0.12, d: h * 0.36, ink: 0.85, role: 3, y: -h * 1.0 });
            things = things.concat(bird(U, 0, -h * 1.06, 0, c.side));
            // The ground, grass and a few stones round its foot.
            things.push({ kind: "disc", w: U * 1.7, h: U * 1.1, ink: 0.14, role: 4, y: tall - h * 0.97, under: true });
            for (var g = 0; g < 7; g++)
                things.push({ kind: "panel", w: h * 0.04, h: h * (0.3 + 0.3 * rnd(g, 5)), ink: 0.6, role: 9, x: (g - 3) * h * 0.2, y: tall - h * 1.08, z: h * 0.2, rz: (g - 3) * 9, radius: 1, fine: true });
            return { things: things, h: h };
        },
        frame: function (c, s, now, drift) {
            var h = s.h, u = share(c, now), step = h * 1.16, low = Math.min(1, (c.n - 1) / 2);
            var lean = steps(c, now, function (i) { return (i % 2 ? -1 : 1) * c.side; }, 0.7);
            return {
                look: { x: lean * c.W * 0.14, y: steps(c, now, function (i) { return Math.max(low, i - 0.4); }, 0.7) * step, yaw: c.side * (20 - 36 * u), pitch: 9 - 14 * u, zoom: 1.02 },
                poses: s.things.map(function (it) {
                    if (it.role === 3)
                        return { m: M(0, it.y, 0) };
                    if (it.role === 4)
                        return { m: chain(M(0, it.y, 0), X(90)) };
                    if (it.role === 9)
                        return { m: put(it, null, drift) };
                    var age = since(c, now, it.i, 0.32);
                    if (age <= 0)
                        return null;
                    // All of them rattle at every new one.
                    var a = 90 * (1 - spring(age, 0.95, 4.4)) * it.dir + 3 * Math.sin(drift * 1.2 + it.i * 2);
                    for (var k = it.i + 1; k < c.n; k++)
                        a += 9 * swing(since(c, now, k, 0.1), 1.8, 4) * Math.exp(-0.5 * (k - it.i));
                    var hub = chain(M(0, it.i * step, 0), Y(a), M(0, 0, h * 0.2)), mid = it.long / 2 - h * 0.34;
                    if (it.role === 2)
                        return { m: chain(hub, M(0, it.y, 1)) };
                    return { m: chain(hub, it.role === 0 ? M(it.dir * mid, 0, 0) : chain(M(it.dir * (mid + it.long / 2), 0, 0), Z(45))) };
                })
            };
        }
    },

    // A ball hops along the line from one pillar to the next.
    pillars: {
        gather: 0.4,
        face: "heavy",
        build: function (c) {
            var U = c.U, h = U * 0.2, widths = [], sizes = [], things = [], high = [];
            each(c, function (i) { sizes.push(sized(c, i, c.W * 0.44, h * 0.62)); widths.push(sizes[i] * c.em[i] + h * 0.5); high.push((rnd(i, c.seed + 3) - 0.5) * U * 0.34); });
            var at = row(widths, h * 0.3);
            each(c, function (i) { things.push({ kind: "box", w: widths[i], h: h, d: U * 0.24, word: i, size: sizes[i], ink: i % 2 ? 0.84 : 1, i: i, role: 0, inner: true, marks: bolts(0.09, -0.6, 0.05, 0.16), tops: [[0.5, 0.5, 0.7, 0.7, -0.4, 1], [0.5, 0.5, 0.5, 0.5, 0.5, 1]] }, { kind: "box", w: widths[i] * 0.6, h: U * 1.5, d: U * 0.15, ink: 0.34, i: i, role: 1, marks: ups(6, 0.5, 0.012, 1, -0.45, 0.12).concat(ups(6, 0.5, 0.004, 1, 0.3, 0.14, 0.9)) }, { kind: "box", w: widths[i] * 0.78, h: U * 0.045, d: U * 0.19, ink: 0.62, i: i, role: 3, marks: [[0.5, 0.75, -1, 0.3, -0.35]] }); });
            things.push({ kind: "disc", w: U * 0.13, h: U * 0.13, ink: 1, role: 2, over: 90, marks: [[0.5, 0.5, -1, 0.26, -0.75, 0.5], [0.5, 0.5, 0.36, 0.36, 2.98, 1], [0.32, 0.2, 0.14, 0.1, -0.2, 1, -30]] });
            return { things: things, at: at, high: high, h: h, r: U * 0.065 };
        },
        frame: function (c, s, now, drift) {
            var U = c.U, h = s.h, u = share(c, now);
            function top(i) { return s.high[i] - h / 2 + sink(i); }
            function sink(i) { return U * 0.075 * (hold(since(c, now, i) * 14) * Math.exp(-3 * Math.max(0, since(c, now, i)))) + U * 0.05 * swing(since(c, now, i), 1.6, 3.5); }
            var i = 0;
            while (i + 1 < c.n && now >= c.t[i + 1])
                i++;
            // In the air it takes just as long as there is till the next word.
            var from, to, f, hop, before = now < c.t[0], spin = 0;
            if (before) {
                f = hold(1 + (now - c.t[0]) / 0.7); from = spot(s.at[0] - c.side * U * 0.9, top(0) - U * 0.5); to = spot(s.at[0], top(0)); hop = U * 0.3;
            } else if (i + 1 < c.n) {
                var gap = c.t[i + 1] - c.t[i], fly = Math.min(gap, 0.62), rest = gap - fly;
                f = hold((now - c.t[i] - rest) / fly); from = spot(s.at[i], top(i)); to = spot(s.at[i + 1], top(i + 1)); hop = U * (0.16 + 0.3 * fly);
            } else {
                f = 0; from = to = spot(s.at[i], top(i)); hop = 0;
            }
            var little = f === 0 ? Math.abs(Math.sin(Math.max(0, since(c, now, i)) * 7)) * U * 0.07 * Math.exp(-2.4 * Math.max(0, since(c, now, i))) : 0;
            var bx = from.x + (to.x - from.x) * f, by = from.y + (to.y - from.y) * f - 4 * hop * f * (1 - f) - s.r - little;
            var squash = f === 0 || f === 1 ? 0 : 0.12 * Math.abs(1 - 2 * f);
            return {
                look: { x: steps(c, now, function (k) { return s.at[k]; }, 0.6), y: steps(c, now, function (k) { return s.high[k]; }, 0.7) - U * 0.09, yaw: c.side * (24 - 44 * u), pitch: -11 + 5 * Math.sin(u * 4), zoom: 0.98 },
                poses: s.things.map(function (it) {
                    if (it.role === 2)
                        return now < c.t[0] - 0.7 ? null : { m: chain(M(bx, by, 0), Y(c.side * (44 * u - 24)), wide(1 - squash * 0.6, 1 + squash), Z((bx - s.at[0]) / s.r * 28)) };
                    var y = s.high[it.i] + sink(it.i), come = out((now + 0.95 - it.i * 0.07) / 0.6);
                    return come <= 0 ? null : { m: M(s.at[it.i], (it.role === 0 ? y : it.role === 3 ? y + h / 2 + U * 0.0225 : y + h / 2 + U * 0.75) + (1 - come) * U * 1.2, 0) };
                })
            };
        }
    },

    // A box in a box in a box: every lid falls open on the next.
    nest: {
        gather: 0.85,
        face: "heavy",
        build: function (c) {
            var w = c.W * 0.62, h = c.U * 0.62, d = c.U * 0.62, things = [];
            each(c, function (i) {
                function wall(side, w, h, ink) { var lines = side === 4 || side === 3 ? ups(7, 0.5, 0.012, 1, side === 3 ? -0.3 : 0.2, 0.125) : planks(5, side === 5 ? 0.16 : 0.18, 0.012); things.push({ kind: "panel", w: w, h: h, ink: ink, edge: true, i: i, role: side, radius: 0, marks: lines.concat(side < 3 ? bolts(0.03, 0.7, 0.06, 0.05) : side === 5 ? dots(8, 0.1, 0.02, 0.5) : []) }); }
                things.push({ kind: "panel", w: w, h: h, word: i, size: sized(c, i, w * 0.84, h * 0.42), ink: i % 2 ? 0.82 : 1, i: i, role: 0, inner: true, radius: 0, marks: bolts(0.035, -0.75, 0.025, 0.045).concat([[0.5, 0.94, 0.16, 0.05, -0.75, 1], [0.5, 0.94, 0.05, 0.02, 0.9, 1], [0.14, 0.12, 0.14, 0.02, -0.4], [0.14, 0.16, 0.1, 0.02, -0.4], [0.86, 0.13, 0.08, 0.08, -0.5, 0, 45]]) });
                wall(1, d, h, 0.34); wall(2, d, h, 0.34); wall(3, w, d, 0.42); wall(4, w, d, 0.24); wall(5, w, h, 0.16);
            });
            return { things: things, w: w, h: h, d: d };
        },
        frame: function (c, s, now, drift) {
            var go = count(c, now, 0.75, 0.42), u = share(c, now), Q = 0.4, w = s.w, h = s.h, d = s.d;
            // The one inside is the same but smaller, on the floor further in; there is one
            // point that is the same in all of them, and the view closes in on that.
            var py = h / 2, pz = -d * 0.42 / (1 - Q);
            return {
                look: { yaw: c.side * (17 - 32 * u), pitch: -9 + 6 * Math.sin(u * 4), roll: c.side * 2 * Math.sin(u * 6), y: h * 0.04, zoom: 0.98 },
                poses: s.things.map(function (it) {
                    var off = it.i - go;
                    if (off < -1.25 || off > 1.4)
                        return null;
                    var box = chain(M(0, py, pz), S(Math.pow(Q, off)), M(0, -py, -pz)), fog = 0;
                    var open = it.i + 1 < c.n ? hold((now - c.t[it.i + 1] + 0.5) / 0.34) : 0, a = 0;
                    if (it.role > 0 && open <= 0)
                        return it.role < 4 ? { m: at(box, it.role), fog: fog } : null;
                    if (it.role > 0)
                        return { m: at(box, it.role), fog: fog };
                    if (it.i > 0 && now < c.t[it.i] - 0.5)
                        return null;
                    a = 92 * bounce(open) - 3 * swing(since(c, now, it.i), 3, 6);
                    return { m: chain(box, M(0, h / 2, 1), X(-a), M(0, -h / 2, 0)) };
                })
            };
            function at(box, side) {
                return side < 3 ? chain(box, M((side === 1 ? -1 : 1) * w / 2, 0, -d / 2), Y(90)) : side < 5 ? chain(box, M(0, (side === 3 ? -1 : 1) * h / 2, -d / 2), X(90)) : chain(box, M(0, 0, -d));
            }
        }
    },

    // Down they come on parachutes.
    parachute: {
        gather: 0.9,
        face: "serifBold",
        build: function (c) {
            var U = c.U, things = [], r = U * 0.3, wedge = 22, seg = 2 * r * Math.tan(wedge / 2 * Math.PI / 180);
            each(c, function (i) {
                var size = sized(c, i, c.W * 0.5, U * 0.2), w = size * c.em[i] + U * 0.14, h = U * (c.rows[i] > 1 ? 0.38 : 0.27);
                for (var k = -3; k <= 3; k++)
                    things.push({ kind: "box", w: seg, h: U * 0.05, d: U * 0.3, ink: k % 2 ? 0.95 : 0.3, edge: true, i: i, role: 1, k: k, marks: [[0.5, 0.78, -1, 0.12, k % 2 ? -0.4 : 0.5]] });
                [-3.5, -1.5, 1.5, 3.5].forEach(function (k) { things.push({ kind: "panel", w: U, h: 2, ink: 0.7, i: i, role: 2, k: k, wide: w, tall: h, radius: 0 }); });
                things.push({ kind: "box", w: w, h: h, d: U * 0.14, word: i, size: size, ink: 1, i: i, role: 0, inner: true, marks: [[0.07, 0.5, 0.05, 1, -0.3], [0.93, 0.5, 0.05, 1, -0.3]].concat(dots(4, 0.05, 0.03, -0.8, 0.07, 0.93), dots(4, 0.95, 0.03, -0.8, 0.07, 0.93)), flanks: [[0.5, 0.5, 1.2, 0.05, -0.5, 0, 45], [0.5, 0.5, 1.2, 0.05, -0.5, 0, -45]] });
            });
            // Clouds that go up past them.
            for (var q = 0; q < 6; q++)
                things.push({ kind: "panel", w: U * (0.34 + 0.24 * rnd(q, 61)), h: U * 0.08, ink: 0.13, role: 4, q: q, radius: 1, under: true, fine: true, marks: [[0.3, 0.1, 1.5, 1.5, 2.13, 1], [0.55, -0.2, 2.1, 2.1, 2.13, 1], [0.76, 0.15, 1.3, 1.3, 2.13, 1]] });
            return { things: things, r: r, wedge: wedge };
        },
        frame: function (c, s, now, drift) {
            var U = c.U, u = share(c, now), r = s.r, drop = U * 0.45;
            return {
                look: { yaw: c.side * (20 - 36 * u), pitch: 7 - 12 * u, roll: 2 * Math.sin(now * 0.9), zoom: 0.88 },
                poses: s.things.map(function (it) {
                    if (it.role === 4) {
                        var span = c.H * 2.2;
                        return { m: M((rnd(it.q, 62) - 0.5) * c.W * 1.7, span / 2 - (rnd(it.q, 63) * span + drift * U * 0.28) % span, -c.W * 0.5) };
                    }
                    var age = since(c, now, it.i, 0.55), next = it.i + 1 < c.n ? Math.max(0, now - c.t[it.i + 1] + 0.5) : 0;
                    if (age <= 0)
                        return null;
                    var y = -c.H * 1.25 * (1 - out(age / 0.75)) + age * U * 0.025 + c.H * (0.9 * next + 1.5 * next * next);
                    if (y > c.H * 1.5)
                        return null;
                    var a = 6 * Math.sin(age * 1.9 + it.i) + 10 * swing(age - 0.3, 0.7, 1.4), x = (it.i % 2 ? 1 : -1) * c.side * c.W * 0.32 * soft(next * 1.8);
                    var top = chain(M(x, y - U * 0.17, -U * 0.6 * soft(next * 4)), Z(a), Y(10 * Math.sin(age * 1.3)));
                    var turn = it.k * s.wedge * Math.PI / 180;
                    if (it.role === 1)
                        return { m: chain(top, Z(it.k * s.wedge), M(0, -r, 0)) };
                    // The load hangs from the rim, by four lines.
                    if (it.role === 2)
                        return { m: chain(top, rod(spot(Math.sin(turn) * r, -Math.cos(turn) * r), spot(it.k / 3.5 * it.wide * 0.44, drop - it.tall / 2), U)) };
                    return { m: chain(top, M(0, drop, 0)) };
                })
            };
        }
    },

    // A carpenter's rule that is unfolded word by word.
    ruler: {
        gather: 0.5,
        face: "plain",
        build: function (c) {
            var h = c.U * 0.25, things = [], lap = h * 0.5;
            each(c, function (i) { var size = sized(c, i, c.W * 0.5, h * 0.56); things.push({ kind: "panel", w: size * c.em[i] + h * 2.3, h: h, word: i, size: size, ink: i % 2 ? 0.12 : 1, edge: true, ticks: true, i: i, role: 0, radius: 0.24, marks: [[0.5, 0.9, -0.9, 0.012, i % 2 ? 0.5 : -0.5], [0.06, 0.5, 0.012, 0.66, i % 2 ? 0.5 : -0.5], [0.94, 0.5, 0.012, 0.66, i % 2 ? 0.5 : -0.5]].concat(ups(16, 0.955, 0.012, 0.09, i % 2 ? 0.55 : -0.55, 0.1)) }); });
            for (var i = 0; i + 1 < c.n; i++)
                things.push({ kind: "disc", w: h * 0.2, h: h * 0.2, ink: 0.55, i: i, role: 1, edge: true, over: 90, marks: [[0.5, 0.5, 0.64, 0.64, 0.4, 1], [0.5, 0.5, 0.5, 0.1, -0.8, 0, 30]] });
            // The pencil that marks it off.
            things.push({ kind: "box", w: h * 1.5, h: h * 0.13, d: h * 0.1, ink: 0.85, role: 2, over: 120, fine: true, marks: [[0.5, 0.36, -1, 0.1, -0.4], [0.5, 0.68, -1, 0.1, -0.4], [0.95, 0.5, -0.1, 1, -0.5], [0.89, 0.5, -0.03, 1, 0.9]] }, { kind: "panel", w: h * 0.092, h: h * 0.092, ink: 0.95, role: 3, over: 119, radius: 0, fine: true, marks: [[0.2, 0.8, 0.4, 0.4, -0.85]] });
            return { things: things, h: h, lap: lap };
        },
        frame: function (c, s, now, drift) {
            var h = s.h, k = c.rtl ? -1 : 1, all = [], flat = [], u = share(c, now);
            // Each turns about the rivet at the end of the one before; `flat` is how it ends up.
            function lay(open) {
                var m = null, list = [];
                for (var i = 0; i < c.n; i++) {
                    var tilt = (i % 2 ? 1 : -1) * 13 * k * c.side, half = s.things[i].w / 2 - s.lap;
                    if (i === 0)
                        m = chain(Z(tilt + 3 * open(0)), M(0, 0, 0));
                    else
                        m = chain(m, M((s.things[i - 1].w / 2 - s.lap) * k, 0, i % 2 ? 3 : -3), Z(2 * tilt + open(i)), M(half * k, 0, 0));
                    list.push(m);
                }
                return list;
            }
            all = lay(function (i) { return i === 0 ? Math.sin(drift) : (i % 2 ? 1 : -1) * 165 * (1 - spring(since(c, now, i, 0.34), 1, 4.6)); });
            flat = lay(function () { return 0; }).map(function (m) { return carried(m, 0, 0, 0); });
            return {
                look: { x: steps(c, now, function (i) { return flat[i].x; }, 0.65), y: steps(c, now, function (i) { return flat[i].y; }, 0.65), roll: steps(c, now, function (i) { return (i % 2 ? -1 : 1) * 8 * k * c.side; }, 0.65),
                    yaw: c.side * (20 - 38 * u), pitch: -12 + 20 * u, zoom: 1.02 },
                poses: s.things.map(function (it) {
                    if (it.role > 1) {
                        var tap = 0, go_ = 0;
                        for (var j = 0; j < c.n; j++) {
                            tap += Math.max(0, swing(since(c, now, j, 0.12), 1.4, 5));
                            go_ = since(c, now, j, 0.3) > 0 ? j : go_;
                        }
                        var f = steps(c, now, function (i) { return flat[i].x; }, 0.65), g = steps(c, now, function (i) { return flat[i].y; }, 0.65);
                        var pen = chain(M(f + c.side * s.things[go_].w * 0.1, g + h * (0.76 + 0.2 * (1 - tap)), 24), Z(c.side > 0 ? 58 : 122));
                        return now < -0.3 ? null : { m: it.role === 2 ? chain(pen, M(h * 0.82, 0, 0)) : chain(pen, M(h * 0.07, 0, 0), wide(2.4, 1), Z(45)) };
                    }
                    var here = since(c, now, it.role === 0 ? it.i : it.i + 1, 0.34);
                    if (here <= 0 && !(it.i === 0 && it.role === 0 && now > -0.6))
                        return null;
                    return { m: it.role === 0 ? all[it.i] : chain(all[it.i], M((s.things[it.i].w / 2 - s.lap) * k, 0, 6)) };
                })
            };
        }
    },

    // They land on a trapdoor, and it opens under them.
    trapdoor: {
        gather: 0.85,
        face: "heavy",
        build: function (c) {
            var U = c.U, hole = c.W * 0.62, things = [], thick = U * 0.035, deep = U * 0.46;
            each(c, function (i) { var size = sized(c, i, hole * 0.76, U * 0.2); things.push({ kind: "box", w: Math.min(hole * 0.92, size * c.em[i] + U * 0.14), h: U * (c.rows[i] > 1 ? 0.4 : 0.29), d: U * 0.26, word: i, size: size, ink: i % 2 ? 0.86 : 1, i: i, role: 0, inner: true, marks: bolts(0.05, -0.65, 0.04, 0.1), tops: [[0.5, 0.5, -1, 0.14, -0.35], [0.5, 0.5, 0.14, 1, -0.35]], flanks: [[0.5, 0.5, 1.3, 0.06, -0.4, 0, 48], [0.5, 0.5, 1.3, 0.06, -0.4, 0, -48]] }); });
            [-1, 1].forEach(function (side) {
                things.push({ kind: "box", w: hole / 2 - 2, h: thick, d: deep, ink: 0.75, role: 1, side: side, tops: planks(5, -0.5, 0.02).concat([[side < 0 ? 0.06 : 0.94, 0.25, 0.3, 0.08, -0.8], [side < 0 ? 0.06 : 0.94, 0.75, 0.3, 0.08, -0.8]]) }, { kind: "box", w: c.W * 0.5, h: thick * 2, d: deep * 1.25, ink: 0.62, role: 2, x: side * (hole / 2 + c.W * 0.25), y: thick * 0.5, stripes: 14, tops: planks(6, -0.4, 0.016) });
                [-1, 1].forEach(function (z) { things.push({ kind: "box", w: thick * 1.4, h: U, d: thick * 1.4, ink: 0.45, role: 2, x: side * (hole / 2 + thick), y: thick * 1.5 + U / 2, z: z * deep * 0.5 }, { kind: "box", w: thick * 0.8, h: thick * 1.3, d: thick * 1.6, ink: 1, role: 2, x: side * hole / 2, y: -thick * 0.1, z: z * deep * 0.36, over: 50, fine: true }); });
            });
            // The lever that lets them go, on its own stand.
            things.push({ kind: "box", w: U * 0.12, h: U * 0.1, d: U * 0.12, ink: 0.8, role: 2, x: -c.side * (hole / 2 + U * 0.17), y: -U * 0.05 - thick * 0.5, z: deep * 0.36, marks: [[0.5, 0.5, 0.5, 0.5, -0.6, 1]] }, { kind: "box", w: U * 0.022, h: U * 0.22, d: U * 0.022, ink: 0.9, role: 3, y: -U * 0.11, over: 20 }, { kind: "disc", w: U * 0.07, h: U * 0.07, ink: 1, role: 3, y: -U * 0.23, over: 21, shine: true });
            return { things: things, hole: hole, thick: thick, deep: deep };
        },
        frame: function (c, s, now, drift) {
            var U = c.U, u = share(c, now), floor = U * 0.2, open = 0, thud = 0;
            for (var i = 0; i < c.n; i++) {
                if (i > 0)
                    open = Math.max(open, Math.min(out((now - c.t[i] + 0.52) / 0.16), 1 - soft((now - c.t[i] + 0.22) / 0.16)));
                thud += swing(since(c, now, i), 3.4, 7);
            }
            return {
                look: { y: U * 0.04 + thud * U * 0.02, yaw: c.side * (25 - 46 * u), pitch: -15 + 7 * Math.sin(u * 4), zoom: 0.96 },
                poses: s.things.map(function (it) {
                    if (it.role === 2)
                        return { m: M(it.x, floor + it.y, it.z || 0) };
                    if (it.role === 3)
                        return { m: chain(M(-c.side * (s.hole / 2 + U * 0.17), floor - U * 0.08, s.deep * 0.36), Z(-c.side * (34 - 74 * open)), M(0, it.y, 0)) };
                    if (it.role === 1)
                        return { m: chain(M(it.side * s.hole / 2, floor, 0), Z(-it.side * (84 * open + 3.5 * Math.max(0, -thud))), M(-it.side * s.hole / 4, 0, 0)) };
                    var age = since(c, now, it.i), fall = it.i + 1 < c.n ? Math.max(0, now - c.t[it.i + 1] + 0.48) : 0, stand = floor - s.thick / 2 - it.h / 2 - U * 0.014;
                    if (age < -0.26 || fall > 0.75)
                        return null;
                    var y = age < 0 ? stand - U * 1.3 * (1 - into(1 + age / 0.26)) : stand - Math.abs(swing(age, 1.7, 5)) * U * 0.09 + U * 9 * fall * fall;
                    return { m: chain(M(0, y, 0), Z(c.side * (it.i % 2 ? 1 : -1) * (5 * swing(age, 1.7, 5) + 60 * fall * fall)), X(-50 * fall * fall)) };
                })
            };
        }
    },

    // A train of cars over the humps of a roller coaster.
    coaster: {
        gather: 0.65,
        face: "heavy",
        build: function (c) {
            var U = c.U, h = U * 0.25, widths = [], sizes = [], things = [], seg = c.W * 0.19;
            each(c, function (i) { sizes.push(sized(c, i, c.W * 0.4, h * 0.6)); widths.push(sizes[i] * c.em[i] + h * 0.46); });
            var at = row(widths, h * 0.5);
            each(c, function (i) {
                things.push({ kind: "box", w: widths[i], h: h, d: h * 0.8, word: i, size: sizes[i], ink: 1, i: i, role: 0, inner: true, marks: [[0.03, 0.5, 0.16, 0.16, -0.75, 1], [0.03, 0.5, 0.08, 0.08, 0.9, 1], [0.5, 0.94, -1, 0.07, -0.45]], tops: [[0.3, 0.5, -0.3, 0.7, -0.6, 0.3], [0.7, 0.5, -0.3, 0.7, -0.6, 0.3]] });
                // Two passengers with their hands up.
                [-1, 1].forEach(function (side) {
                    things.push({ kind: "disc", w: h * 0.27, h: h * 0.29, ink: 0.8, i: i, role: 6, x: side * widths[i] * 0.2, y: -h * 0.25, k: side, fine: true, marks: [[0.36, 0.45, 0.1, 0.13, -0.9, 1], [0.64, 0.45, 0.1, 0.13, -0.9, 1], [0.5, 0.72, 0.24, 0.16, -0.9, 1]] });
                    [-1, 1].forEach(function (arm) { things.push({ kind: "panel", w: h * 0.06, h: h * 0.34, ink: 0.7, i: i, role: 6, x: side * widths[i] * 0.2 + arm * h * 0.2, y: -h * 0.3, k: side, rz: arm * 16, radius: 1, fine: true }); });
                });
                [-1, 1].forEach(function (side) { things.push({ kind: "disc", w: h * 0.24, h: h * 0.24, ink: 0.7, i: i, role: 1, x: side * (widths[i] / 2 - h * 0.26), spoke: true, marks: [[0.5, 0.5, 0.8, 0.8, -0.4, 1]] }); });
                if (i > 0)
                    things.push({ kind: "box", w: h, h: h * 0.07, d: h * 0.07, ink: 0.6, i: i, role: 2 });
            });
            for (var k = 0; k < 12; k++) {
                [-1, 1].forEach(function (side) { things.push({ kind: "box", w: seg, h: h * 0.07, d: h * 0.07, ink: 0.75, k: k - 6, role: 3, z: side * h * 0.4 }); });
                things.push({ kind: "box", w: h * 0.08, h: h * 0.05, d: h * 0.9, ink: 0.55, k: k - 6, role: 4 });
                if (k % 2)
                    things.push({ kind: "box", w: h * 0.1, h: U * 1.4, d: h * 0.1, ink: 0.35, k: k - 6, role: 5, marks: ups(1, 0.5, 0.004, 1, 0.5, 0.5).concat([[0.5, 0.03, -2.4, 0.02, 2.5], [0.5, 0.25, -1, 0.01, 0.7], [0.5, 0.5, -1, 0.01, 0.7]]) });
            }
            return { things: things, h: h, at: at, widths: widths, seg: seg };
        },
        frame: function (c, s, now, drift) {
            var h = s.h, U = c.U, u = share(c, now), roll = -c.side * c.W * 0.55 * (now + 2);
            // The track as it runs along the page.
            function hill(x) { return U * (0.13 * Math.sin(x / c.W * 3.1) + 0.05 * Math.sin(x / c.W * 7.3 + 1)); }
            function on(x) { return spot(x, hill(x)); }
            // Where a car is that stands on it with both its wheels.
            function car(i) {
                var x = s.at[i] + roll, half = s.widths[i] / 2 - h * 0.26, a = hill(x - half), b = hill(x + half);
                return chain(M(x, (a + b) / 2, 0), Z(Math.atan2(b - a, 2 * half) * 57.3), M(0, -h * 0.155, 0));
            }
            var x = steps(c, now, function (i) { return s.at[i]; }, 0.7) + roll, first = Math.round(x / s.seg), slope = Math.atan2(hill(x + s.seg) - hill(x - s.seg), 2 * s.seg) * 57.3;
            return {
                look: { x: x, y: hill(x) - h * 0.55, roll: -slope * 0.5, yaw: c.side * (26 - 48 * u), pitch: -13 + 6 * Math.sin(u * 4), zoom: 0.98 },
                poses: s.things.map(function (it) {
                    if (it.role > 2 && it.role < 6) {
                        var p = on((first + it.k) * s.seg), q = on((first + it.k + 1) * s.seg);
                        if (it.role === 3)
                            return { m: rod(spot(p.x, p.y, it.z), spot(q.x, q.y, it.z), s.seg * 0.995) };
                        return { m: M(p.x, p.y + (it.role === 4 ? h * 0.06 : h * 0.09 + U * 0.7), 0) };
                    }
                    var at_ = s.at[it.i] + roll;
                    if (Math.abs(at_ - x) > c.W * 1.3)
                        return null;
                    var m = car(it.i);
                    if (it.role === 2)
                        return { m: rod(carried(car(it.i - 1), s.widths[it.i - 1] / 2, -h * 0.35, 0), carried(m, -s.widths[it.i] / 2, -h * 0.35, 0), h) };
                    if (it.role === 1)
                        return { m: chain(m, M(it.x, 0, h * 0.42), Z(roll / h / 0.12 * 57)) };
                    if (it.role === 6)
                        return { m: put(it, chain(m, M(0, -h * 1.12 - h * 0.12 * Math.abs(Math.sin(drift * 5 + it.i * 2 + it.k)), h * 0.05)), drift) };
                    return { m: chain(m, M(0, -h * 0.6 - Math.abs(swing(since(c, now, it.i, 0.05), 2, 5)) * h * 0.16, 0)) };
                })
            };
        }
    },

    // A fan, opened blade by blade.
    fan: {
        gather: 0.55,
        face: "serifBold",
        build: function (c) {
            var R = c.W * 0.78, h = c.U * 0.24, k = c.rtl ? -1 : 1, things = [];
            each(c, function (i) { things.push({ kind: "panel", w: R, h: h, word: i, size: sized(c, i, R * 0.6, h * 0.62), ink: i % 2 ? 0.1 : 1, edge: true, i: i, role: 0, radius: 0.3, aside: k * R * 0.13, marks: (function () { var a = i % 2 ? 0.5 : -0.45, all = [[0.5, 0.09, -0.92, 0.014, a, 0], [0.5, 0.91, -0.92, 0.014, a, 0]], end = k > 0 ? 0.965 : 0.035; [0.26, 0.42, 0.58, 0.74].forEach(function (y) { all.push([end, y, 0.09, 0.09, a, 1]); }); for (var q = 0; q < 3; q++) all.push([k > 0 ? 0.17 + 0.035 * q : 0.83 - 0.035 * q, 0.5, 0.07, 0.62 - 0.12 * q, a, 1]); return all; })() }); });
            things.push({ kind: "disc", w: h * 0.46, h: h * 0.46, ink: 0.5, edge: true, role: 1, over: 200 }, { kind: "disc", w: h * 0.16, h: h * 0.16, ink: 0.05, role: 1, over: 210 });
            // A tassel hangs from the rivet.
            things.push({ kind: "panel", w: Math.max(2, h * 0.03), h: h * 1.1, ink: 0.8, role: 2, y: h * 0.55, radius: 0, over: 190 }, { kind: "disc", w: h * 0.2, h: h * 0.2, ink: 1, role: 2, y: h * 1.14, over: 192 }, { kind: "panel", w: h * 0.2, h: h * 0.62, ink: 0.85, role: 2, y: h * 1.5, radius: 0.2, over: 191, marks: ups(5, 0.55, 0.03, 0.9, -0.5, 0.14).concat([[0.5, 0.08, -1, 0.07, -0.7]]) });
            return { things: things, R: R, h: h, k: k };
        },
        frame: function (c, s, now, drift) {
            var go = count(c, now, 0.55), was = steps(c, now - 0.1, function (i) { return i; }, 0.55), u = share(c, now), R = s.R, k = s.k, px = -k * R * 0.5;
            return {
                look: { yaw: c.side * (18 - 34 * u), pitch: 14 - 24 * u, roll: 2 * Math.sin(drift * 0.8), x: k * R * 0.04, zoom: 0.98 + 0.04 * u },
                poses: s.things.map(function (it) {
                    if (it.role === 1)
                        return { m: M(px, 0, 8) };
                    if (it.role === 2)
                        return { m: chain(M(px, 0, 8), Z(7 * Math.sin(drift * 1.7) - (go - was) * 60 * k), M(0, it.y, 0)), a: hold((now + 0.5) * 3) };
                    var off = it.i - go, come = out((now + 0.8) / 0.6);
                    if (off < -7 || off > 3)
                        return null;
                    // Those that were sung stand open above; the rest lie closed under this one.
                    var a = off < 0 ? off * 24 + (go - was) * 14 * Math.min(1, -off) : 0;
                    a += (1 - come) * 80 + 1.2 * Math.sin(drift * 1.6 + it.i) - 6 * swing(since(c, now, it.i, 0.05), 1.7, 5);
                    return { m: chain(M(px, 0, -it.i * 1.2), Z(a * k), M(k * (R / 2 - s.h * 0.32), 0, 0)), text: hold(1 - off * 1.1) };
                })
            };
        }
    },

    // Two cages on one rope: as one comes up the other goes down.
    pulley: {
        gather: 0.8,
        face: "heavy",
        build: function (c) {
            var U = c.U, far = c.W * 0.27, rw = U * 0.1, things = [], thin = Math.max(2, U * 0.007);
            each(c, function (i) {
                var size = sized(c, i, c.W * 0.44, U * 0.2), w = size * c.em[i] + U * 0.14, h = U * (c.rows[i] > 1 ? 0.4 : 0.3), end = (i + (c.side > 0 ? 0 : 1)) % 2 ? 1 : -1;
                things.push({ kind: "box", w: w, h: h, d: U * 0.2, word: i, size: size, ink: i % 4 > 1 ? 0.84 : 1, i: i, role: 0, end: end, inner: true, marks: bolts(0.06, -0.65, 0.035, 0.09).concat([[0.5, 0.965, -1, 0.05, -0.3]]), flanks: planks(5, -0.35, 0.03), tops: [[0.5, 0.5, 0.4, 0.4, -0.5, 1]] }, { kind: "panel", w: thin, h: U, ink: 0.8, i: i, role: 1, end: end, tall: h, radius: 0 });
                [-1, 1].forEach(function (side) { things.push({ kind: "panel", w: U * 0.3, h: thin, ink: 0.8, i: i, role: 2, end: end, side: side, wide: w, tall: h, radius: 0 }); });
            });
            [-1, 1].forEach(function (end) { things.push({ kind: "disc", w: rw * 2, h: rw * 2, ink: 0.85, spoke: true, role: 3, end: end, over: 30, marks: [[0.5, 0.5, 0.88, 0.88, -0.3, 1], [0.5, 0.5, 0.76, 0.76, 0.5, 1], [0.5, 0.5, 0.12, 0.72, -0.75]] }, { kind: "disc", w: rw * 0.5, h: rw * 0.5, ink: 1, role: 5, end: end, over: 40, fine: true }, { kind: "box", w: U * 0.035, h: U * 0.26, d: U * 0.035, ink: 0.5, role: 4, x: end * (far - rw), y: -U * 0.13, z: -U * 0.03 }); });
            things.push({ kind: "panel", w: 2 * (far - rw), h: thin, ink: 0.8, role: 4, x: 0, y: -rw, radius: 0 }, { kind: "box", w: far * 2.7, h: U * 0.07, d: U * 0.12, ink: 0.6, role: 4, x: 0, y: -U * 0.27, z: -U * 0.03, marks: dots(12, 0.24, 0.14, -0.7, 0.03).concat(dots(12, 0.76, 0.14, -0.7, 0.03)) });
            // The hooks they hang on.
            [-1, 1].forEach(function (end) { things.push({ kind: "disc", w: U * 0.05, h: U * 0.05, ink: 0.9, role: 6, end: end, over: 40, marks: [[0.5, 0.5, 0.5, 0.5, -0.8, 1]] }); });
            return { things: things, far: far, rw: rw };
        },
        frame: function (c, s, now, drift) {
            var U = c.U, go = count(c, now, 0.62, 0.5), u = share(c, now), wheel = -U * 0.36, high = U * 0.1, D = U * 1.05;
            // Which end is up, -1..1.
            var turn = steps(c, now, function (i) { return ((i + (c.side > 0 ? 0 : 1)) % 2 ? 1 : -1); }, 0.62, 0.5), bob = 0;
            for (var i = 0; i < c.n; i++)
                bob += swing(since(c, now, i, 0.1), 1.8, 4);
            function low(end) { return high + D * (1 - end * turn) / 2 + bob * U * 0.03 * end * turn; }
            return {
                look: { x: turn * s.far * 0.62, y: -U * 0.05, yaw: c.side * (21 - 38 * u), pitch: 7 - 13 * u, roll: turn * 1.6, zoom: 0.97 },
                poses: s.things.map(function (it) {
                    if (it.role === 4)
                        return { m: M(it.x, wheel + it.y, it.z || 0) };
                    // Turned by just the rope that runs over it.
                    if (it.role === 3)
                        return { m: chain(M(it.end * (s.far - s.rw), wheel, 0), Z(turn * D / 2 / s.rw * 57.3)) };
                    if (it.role === 5)
                        return { m: M(it.end * (s.far - s.rw), wheel, 1) };
                    if (it.role === 6) {
                        var held = null;
                        s.things.forEach(function (one) { if (one.role === 0 && one.end === it.end && Math.abs(one.i - go) < 1) held = one; });
                        return held ? { m: M(it.end * s.far, low(it.end) - held.h / 2 - U * 0.1, 1) } : null;
                    }
                    if (Math.abs(it.i - go) >= 1)
                        return null;
                    var x = it.end * s.far, y = low(it.end), eye = y - it.tall / 2 - U * 0.1;
                    if (it.role === 1) {
                        var top = wheel;
                        return { m: chain(M(x, (top + eye) / 2, 0), wide(1, Math.max(0.01, (eye - top) / U))) };
                    }
                    if (it.role === 2)
                        return { m: rod(spot(x, eye), spot(x + it.side * it.wide * 0.44, y - it.tall / 2), U * 0.3) };
                    return { m: M(x, y, 0) };
                })
            };
        }
    },

    // An engine: wheels turn, rods push, and each word is thrust up on its beat.
    pistons: {
        gather: 0.55,
        face: "heavy",
        build: function (c) {
            var U = c.U, h = U * 0.24, widths = [], sizes = [], things = [], r = U * 0.12;
            each(c, function (i) { sizes.push(sized(c, i, c.W * 0.44, h * 0.6)); widths.push(Math.max(r * 2.3, sizes[i] * c.em[i] + h * 0.44)); });
            var at = row(widths, h * 0.32), from = at[0] - widths[0] / 2, to = at[c.n - 1] + widths[c.n - 1] / 2;
            each(c, function (i) {
                things.push({ kind: "box", w: widths[i], h: h, d: h * 0.8, word: i, size: sizes[i], ink: i % 2 ? 0.86 : 1, i: i, role: 0, inner: true, marks: bolts(0.08, -0.65, 0.045, 0.14).concat([[0.5, 0.06, -1, 0.03, -0.35], [0.5, 0.95, -1, 0.04, -0.4]]), tops: [[0.5, 0.5, 0.6, 0.6, -0.4, 1]] }, { kind: "disc", w: r * 2, h: r * 2, ink: 0.55, i: i, role: 1, spoke: true, marks: [[0.5, 0.5, 0.9, 0.9, 0.35, 1], [0.5, 0.5, 0.72, 0.72, -0.45, 1], [0.5, 0.5, 0.12, 0.7, 0.4], [0.5, 0.5, 0.24, 0.24, 0.8, 1]] },
                    { kind: "disc", w: r * 0.36, h: r * 0.36, ink: 1, i: i, role: 2, over: 60 }, { kind: "box", w: U, h: U * 0.028, d: U * 0.028, ink: 0.8, i: i, role: 3 });
            });
            // Walls between them that they run along, and the bed the wheels stand in.
            for (var k = 0; k <= c.n; k++)
                things.push({ kind: "box", w: h * 0.09, h: U * 0.74, d: h * 0.7, ink: 0.32, marks: dots(1, 0.06, 0.05, 0.8).concat(dots(1, 0.94, 0.05, 0.8), dots(1, 0.5, 0.05, 0.8)), flanks: ups(3, 0.5, 0.02, 0.86, 0.35, 0.25), role: 4, x: k === 0 ? from - h * 0.16 : at[k - 1] + widths[k - 1] / 2 + h * 0.16, y: U * 0.11 });
            things.push({ kind: "box", w: to - from + h * 0.9, h: U * 0.1, d: h * 1.3, ink: 0.7, role: 4, x: (from + to) / 2, y: U * 0.53, marks: dots(6 + 5 * c.n, 0.28, 0.16, -0.6, 0.015).concat([[0.5, 0.66, -0.98, 0.1, -0.35]]) });
            // Steam, let off on every beat.
            for (var q = 0; q < 5; q++)
                things.push({ kind: "disc", w: U * 0.11, h: U * 0.11, ink: 0.45, role: 5, k: q, fine: true });
            return { things: things, h: h, r: r, at: at };
        },
        frame: function (c, s, now, drift) {
            var U = c.U, h = s.h, r = s.r, u = share(c, now), axle = U * 0.36, long = U * 0.3;
            return {
                look: { x: steps(c, now, function (i) { return s.at[i]; }, 0.65), y: U * 0.06, yaw: c.side * (27 - 50 * u), pitch: -14 + 7 * Math.sin(u * 4), zoom: 0.98 },
                poses: s.things.map(function (it) {
                    if (it.role === 5) {
                        var live = 0;
                        while (live + 1 < c.n && now >= c.t[live + 1])
                            live++;
                        var gone = since(c, now, live) - 0.05 * it.k;
                        if (gone <= 0 || gone > 0.9)
                            return null;
                        var side = it.k % 2 ? 1 : -1;
                        return { m: chain(M(s.at[live] + side * (h * 0.5 + U * 0.42 * out(gone / 0.9)), axle + U * 0.1 - U * 0.3 * gone * (1 + 0.4 * it.k), h * 0.7), S(0.4 + 1.5 * gone)), a: 0.5 * hold((0.9 - gone) * 1.6) };
                    }
                    if (it.role === 4)
                        return { m: M(it.x, it.y, 0) };
                    // Round and round, so that it is at the top as its word is sung, and
                    // then slower and slower.
                    var age = since(c, now, it.i), a = age < 0 ? age * 5.4 : 5.4 * 0.5 * (1 - Math.exp(-age / 0.5)), px = r * 0.72 * Math.sin(a), py = -r * 0.72 * Math.cos(a), x = s.at[it.i];
                    var foot = axle + py - Math.sqrt(long * long - px * px);
                    if (it.role === 0)
                        return { m: M(x, foot - h / 2, 0) };
                    if (it.role === 1)
                        return { m: chain(M(x, axle, 0), Z(a * 57.3 + 90)) };
                    if (it.role === 2)
                        return { m: M(x + px, axle + py, U * 0.032) };
                    return { m: rod(spot(x + px, axle + py, U * 0.016), spot(x, foot, U * 0.016), U) };
                })
            };
        }
    }
};
