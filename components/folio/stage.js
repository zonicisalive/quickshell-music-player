.pragma library
.import "folio.js" as Folio

// Folio's little 3D plays: things that are built, driven, opened or knocked over
// as the line is sung. FolioStage plays them.
//
// A play has two functions. `build(c)` says once a line what is on the stage, as
// { things: [...] } and whatever else it wants to remember. `frame(c, s, now, drift)`
// says where all of it is at `now`, in seconds from the first word: { look, poses },
// `look` being the view as FolioSpace takes it and `poses` one { m, a } a thing: its
// place as a matrix, and how much there is of it. Everything follows from the time
// alone, so nothing is kept from frame to frame, and any moment can be gone to.
//
// `c` is the line: n words, em[i] as wide as they are, t[i] when they are sung, end
// when the next line is, W and H of the page, U its smaller measure, side -1 or 1.
//
// `gather`: words come together until there is this many seconds to read them, and
// are one word to the play.
//
// A thing: kind "word" (letters alone), "panel" (a flat card), "box" or "disc";
// w, h, d in pixels; word, the index of what stands on it, set `size` big; ink, how
// much of the page's ink it is made of, 0..1; line, only its outline. On its front:
// inner, a fine line round the edge; windows, [across, down]; stripes, that many
// slanting bars; marks, small shapes drawn on it, `tops` on the top of a box and `flanks`
// on its sides: [x, y, w, h, a, round, turned], x and y the middle as a share of the face,
// w and h in heights of it, or w as a share of its width if it is below 0; `a` how strong,
// in ink, or in paper below 0, and from 2 on solid. These cost nothing as it moves, and
// are left out as well where the page is light, unless `needed`. `fine` things are trimmings, left out
// where the page is kept light: they come after all others.

var M = Folio.moved, X = Folio.turnedX, Y = Folio.turnedY, Z = Folio.turnedZ, S = Folio.scaled;
function chain() {
    var m = arguments[0];
    for (var k = 1; k < arguments.length; k++)
        m = Folio.times(m, arguments[k]);
    return m;
}
function wide(x, y, z) { return [x, 0, 0, 0, 0, y, 0, 0, 0, 0, z === undefined ? 1 : z, 0, 0, 0, 0, 1]; }
function rnd(a, b) { return Folio.noise(a + 7, b + 101); }
function hold(u) { return u < 0 ? 0 : u > 1 ? 1 : u; }
function soft(u) { u = hold(u); return u * u * (3 - 2 * u); }
function out(u) { u = 1 - hold(u); return 1 - u * u * u; }
function into(u) { u = hold(u); return u * u; }
// 0 until its time, then to 1 and past it, `f` swings a second, dying at `k`.
function spring(age, f, k) { return age <= 0 ? 0 : 1 - Math.exp(-k * age) * Math.cos(2 * Math.PI * f * age); }
// What is left of a push: 0, up, and dying away.
function swing(age, f, k) { return age <= 0 ? 0 : Math.exp(-k * age) * Math.sin(2 * Math.PI * f * age); }
function bounce(u) {
    u = hold(u);
    return u < 0.55 ? u * u / 0.3025 : u < 0.83 ? 1 - 0.13 * (1 - Math.pow((u - 0.69) / 0.14, 2)) : 1 - 0.03 * (1 - Math.pow((u - 0.915) / 0.085, 2));
}
// From one word's value to the next one's, there as the word is sung.
function steps(c, now, value, time, lead) {
    var v = value(0);
    for (var i = 1; i < c.n; i++) {
        var T = Math.min(time, Math.max(0.2, (c.t[i] - c.t[i - 1]) * 0.7));
        var u = (now - c.t[i] + (lead === undefined ? 0.75 * T : lead)) / T;
        if (u <= 0)
            break;
        v += (value(i) - value(i - 1)) * soft(u);
    }
    return v;
}
// n upright marks in a row.
function ups2(n, y, w, h, a, from, to) { var all = []; for (var k = 0; k < n; k++) all.push([from + (to - from) * k / (n - 1), y, w, h, a, 0]); return all; }
function each(c, make) { var all = []; for (var i = 0; i < c.n; i++) all.push(make(i)); return all; }
function sized(c, i, room, most) { return Math.min(c.rows[i] > 1 ? most * 0.68 : most, room / Math.max(0.6, c.em[i])); }
// How far through the line, 0..1.
function share(c, now) { return hold(now / Math.max(0.8, c.end)); }
function block(c, w, h, options) {
    return Folio.fit(c.em, w, h, Object.assign({ gap: 0.3, lead: 1.2, center: true, rtl: c.rtl, maxSize: c.H * 0.24 }, options));
}

var plays = {
    // Words are the wagons of a train that shunts by.
    train: {
        gather: 0.6,
        face: "heavy",
        build: function (c) {
            var h = c.U * 0.34, x = 0, at = [], things = [], r = c.U * 0.055;
            each(c, function (i) {
                var size = sized(c, i, c.W * 0.52, h * 0.56), w = size * c.em[i] + h * 0.5;
                at.push(x + w / 2);
                things.push({ kind: "box", w: w, h: h, d: h * 0.8, word: i, size: size, ink: 1, role: 0, i: i, x: x + w / 2, inner: true });
                things.push({ kind: "box", w: w * 0.94, h: h * 0.07, d: h * 0.62, ink: 0.62, role: 5, i: i, x: x + w / 2, y: -h * 0.54, roof: true });
                [-1, 1].forEach(function (side) { things.push({ kind: "disc", w: r * 2, h: r * 2, ink: 0.75, role: 1, x: x + w / 2 + side * (w / 2 - r * 1.8), i: i, spoke: true }); });
                things.push({ kind: "box", w: h * 0.12, h: h * 0.07, d: h * 0.07, ink: 0.6, role: 2, x: x + w + h * 0.09, i: i, over: -600 });
                x += w + h * 0.18;
            });
            things.push({ kind: "panel", w: c.W * 5, h: 3, ink: 0.8, role: 3, z: h * 0.4 }, { kind: "panel", w: c.W * 5, h: 3, ink: 0.4, role: 3, z: -h * 0.4 });
            for (var k = 0; k < 15; k++)
                things.push({ kind: "panel", w: h * 0.1, h: h * 1.1, ink: 0.34, role: 4, k: k });
            // The engine, ahead of the first one: cab, boiler, chimney and all.
            function part(kind, w, tall, x, y, ink, more) { things.push(Object.assign({ kind: kind, w: w * h, h: tall * h, x: x * h, y: y * h, ink: ink, role: 5, i: 0 }, more)); }
            part("box", 0.17, 0.07, -0.095, 0.3, 0.6, { d: h * 0.07 });
            part("box", 0.66, 0.98, -0.52, 0, 1, { d: h * 0.8 });
            part("box", 0.82, 0.07, -0.52, -0.535, 0.62, { d: h * 0.94 });
            part("panel", 0.34, 0.32, -0.52, -0.2, 0.06, { z: h * 0.41, over: 60, radius: 0.12 });
            part("box", 1.2, 0.56, -1.455, 0.13, 0.9, { d: h * 0.56 });
            part("box", 0.17, 0.36, -1.8, -0.34, 0.9, { d: h * 0.17 });
            part("box", 0.25, 0.08, -1.8, -0.565, 0.62, { d: h * 0.25 });
            part("box", 0.2, 0.15, -1.3, -0.235, 0.7, { d: h * 0.2 });
            part("box", 0.16, 0.24, -2.145, 0.36, 0.6, { d: h * 0.6 });
            [-0.6, -1.15, -1.7].forEach(function (at_) { things.push({ kind: "disc", w: r * 2.5, h: r * 2.5, ink: 0.75, role: 1, x: at_ * h, i: 0, spoke: true, big: true }); });
            things.push({ kind: "panel", w: h * 1.16, h: h * 0.05, ink: 0.35, role: 6, x: -1.15 * h, over: 90, radius: 0.5 });
            for (var p = 0; p < 6; p++)
                things.push({ kind: "disc", w: h * 0.62, h: h * 0.62, ink: 0.32, role: 7, k: p });
            // Bands round the boiler, and what stands along the line.
            [-1.0, -1.36, -1.72].forEach(function (at_) { part("panel", 0.035, 0.56, at_, 0.13, 0.25, { z: h * 0.29, over: 60, fine: true, radius: 0 }); });
            for (var t = 0; t < 5; t++)
                things.push({ kind: "panel", w: h * 0.05, h: h * 2.7, ink: 0.42, role: 8, x: (t - 2) * c.W * 0.62, y: -h * 0.72, z: -h * 1.5, fine: true, radius: 0 },
                    { kind: "panel", w: h * 0.5, h: h * 0.05, ink: 0.42, role: 8, x: (t - 2) * c.W * 0.62, y: -h * 1.86, z: -h * 1.49, fine: true, radius: 0 });
            [-0.2, 0.2].forEach(function (at_) { things.push({ kind: "panel", w: c.W * 5, h: 1.5, ink: 0.3, role: 8, x: 0, y: -h * 1.9, z: -h * (1.49 + at_ * 0.1), dy: at_ * h * 0.25, fine: true, radius: 0 }); });
            return { things: things, at: at, h: h, r: r };
        },
        frame: function (c, s, now, drift) {
            var h = s.h, pull = -steps(c, now, function (i) { return s.at[i]; }, 0.7);
            pull += c.W * 1.5 * (1 - out((now + 0.45) / 0.75)) - c.W * 5 * into((now - c.end + 0.35) / 0.9);
            var u = share(c, now), floor = h / 2 + s.r * 1.63, gap = h * 0.62;
            return {
                look: { yaw: c.side * (30 - 52 * u), pitch: -17 + 7 * Math.sin(u * 3), y: h * 0.05, zoom: 0.96 + 0.1 * u },
                poses: s.things.map(function (it) {
                    if (it.role === 8)
                        return { m: M(it.x, it.y + (it.dy || 0), it.z) };
                    // Smoke, left hanging as the engine goes on.
                    if (it.role === 7) {
                        var f = (drift * 0.55 + it.k / 6) % 1, sx = -1.8 * h + pull + (0.15 + 1.3 * f) * h * f;
                        return Math.abs(sx) > c.W * 1.7 ? null : { m: chain(M(sx, -h * (0.62 + 1.25 * f), h * 0.1 * Math.sin(it.k * 2.4)), S(0.28 + 0.9 * f)), a: 0.62 * (1 - f) * hold(f * 9) };
                    }
                    if (it.role < 3 || it.role < 7 && it.role > 4) {
                        var x = it.x + pull, bump = Math.sin(x / c.U * 9 + it.i) * h * 0.012;
                        if (Math.abs(x) > c.W * 1.7)
                            return null;
                        // Each one is jerked as the slack is taken up.
                        var jerk = swing(now - c.t[Math.min(c.n - 1, it.i)], 2.2, 5) * h * 0.09;
                        if (it.roof)
                            return { m: chain(M(x + jerk, bump, 0), Z(jerk / h * 9), M(0, it.y, 0)) };
                        if (it.role === 5)
                            return { m: M(x + jerk, bump + it.y, it.z || 0) };
                        // The rod goes round with the wheels it joins.
                        if (it.role === 6)
                            return { m: M(x - s.r * 0.62 * Math.sin(x / s.r / 1.25), h / 2 + s.r * 0.35 + s.r * 0.62 * Math.cos(x / s.r / 1.25), h * 0.44) };
                        return it.role === 0 ? { m: chain(M(x + jerk, bump, 0), Z(jerk / h * 9)) }
                            : it.role === 1 ? { m: chain(M(x, h / 2 + s.r * (it.big ? 0.35 : 0.6), h * 0.41), Z(x / s.r * (it.big ? 46 : 57))) } : { m: M(x + jerk / 2, h * 0.3, 0) };
                    }
                    return it.role === 3 ? { m: M(0, floor, it.z) } : { m: chain(M((it.k - 7) * gap, floor + 2, 0), X(90)) };
                })
            };
        }
    },

    // Each word stands to be read, then falls flat and is the road to the next.
    bridge: {
        gather: 0.7,
        face: "heavy",
        build: function (c) {
            var w = c.W * 0.62, L = c.U * 0.42, things = each(c, function (i) {
                return { kind: "panel", w: w, h: L * 0.97, word: i, size: sized(c, i, w * 0.86, L * 0.62), ink: i % 2 ? 0.86 : 1, i: i, radius: 0.04 };
            });
            for (var k = 0; k < c.n; k++)
                [-1, 1].forEach(function (side) { things.push({ kind: "box", w: L * 0.07, h: L * 0.42, d: L * 0.07, ink: 0.7, k: k, x: side * (w / 2 + L * 0.036) }); });
            // A rail along each length of road, and water far below.
            for (var r = 0; r < c.n; r++)
                [-1, 1].forEach(function (side) { things.push({ kind: "box", w: L * 0.045, h: L * 0.045, d: L * 0.96, ink: 0.6, rail: r, x: side * (w / 2 + L * 0.036) }); });
            for (var q = 0; q < 9; q++)
                things.push({ kind: "panel", w: c.W * (0.16 + 0.3 * rnd(q, 31)), h: L * 0.05, ink: 0.26, wave: q, x: c.W * (rnd(q, 32) - 0.5) * 2.2, fine: true, radius: 0.5 });
            return { things: things, L: L };
        },
        frame: function (c, s, now, drift) {
            var L = s.L, go = steps(c, now, function (i) { return i; }, 0.5), u = share(c, now);
            return {
                look: { z: -go * L, y: -L * 0.12, pitch: -24 - 9 * Math.sin(u * 5), yaw: c.side * (13 - 26 * u), roll: c.side * 2 * Math.sin(drift * 0.8) },
                poses: s.things.map(function (it) {
                    if (it.wave !== undefined) {
                        var far = (it.wave * 0.61 + 6 + go) % 5.5;
                        return { m: chain(M(it.x + Math.sin(drift * 0.9 + it.wave) * L * 0.2, L * 2.1, -(go + 4.4 - far) * L), X(90)), a: hold(far) * hold(5.5 - far) };
                    }
                    if (it.rail !== undefined) {
                        var there = it.rail + 1 < c.n ? hold((now - c.t[it.rail + 1] + 0.1) / 0.3) : 0;
                        return there <= 0 || it.rail < go - 2.2 ? null : { m: chain(M(it.x, L * 0.063, -it.rail * L), wide(1, 1, there), M(0, 0, -L / 2)) };
                    }
                    // Up out of the road as it gets there.
                    if (it.k !== undefined) {
                        var out_ = spring(now - c.t[it.k] + 0.2, 1.6, 7);
                        return out_ <= 0 || it.k < go - 1.4 ? null : { m: chain(M(it.x, L * 0.54, -it.k * L), wide(1, Math.max(0.02, out_)), M(0, -L * 0.21, 0)) };
                    }
                    var age = now - c.t[it.i] + 0.12, next = it.i + 1 < c.n ? now - c.t[it.i + 1] + 0.32 : -1;
                    if (age <= 0 || it.i < go - 2.2)
                        return null;
                    // Up from under the far side of the edge, clear of the road, then down again.
                    var up = 112 * (1 - spring(age, 1.5, 6.5)), down = 90 * bounce(next / 0.36);
                    return { m: chain(M(0, L * 0.5, -it.i * L), X(up + down), M(0, -L * 0.5, 0)), a: hold(age * 9) };
                })
            };
        }
    },

    // A crane sets each word down on the last.
    hoist: {
        gather: 0.62,
        face: "heavy",
        build: function (c) {
            var h = c.U * 0.3, things = [];
            each(c, function (i) {
                var size = sized(c, i, c.W * 0.6, h * 0.6);
                things.push({ kind: "box", w: size * c.em[i] + h * 0.45, h: h * 0.96, d: h * 0.9, word: i, size: size, ink: i % 2 ? 0.88 : 1, i: i, inner: true });
            });
            each(c, function (i) { things.push({ kind: "panel", w: 3, h: c.H * 1.6, ink: 0.7, i: i, cable: true }); });
            each(c, function (i) { things.push({ kind: "disc", w: h * 0.16, h: h * 0.16, line: 0.02, ink: 0.8, i: i, hook: true }); });
            // What it all stands on, and a tower of the crane behind it.
            things.push({ kind: "box", w: c.W * 0.84, h: h * 0.1, d: h * 1.9, ink: 0.42, base: 1, i: 0 }, { kind: "box", w: c.W * 0.62, h: h * 0.1, d: h * 1.4, ink: 0.6, base: 0, i: 0 });
            for (var k = 0; k < 7; k++)
                things.push({ kind: "panel", w: h * 0.62, h: h * 1.02, ink: 0.3, line: 0.05, mast: k, i: 0, fine: true, radius: 0 }, { kind: "panel", w: h * 1.12, h: h * 0.03, ink: 0.3, mast: k, slant: k % 2 ? 58 : -58, i: 0, fine: true, radius: 0 });
            things.push({ kind: "box", w: h * 0.95, h: h * 0.2, d: h * 0.5, ink: 0.42, foot: true, i: 0, fine: true });
            return { things: things, h: h };
        },
        frame: function (c, s, now, drift) {
            var h = s.h, top = steps(c, now, function (i) { return i; }, 0.55), thud = 0;
            for (var i = 0; i < c.n; i++)
                thud += swing(now - c.t[i], 3.2, 8) * h * 0.09;
            // The higher it is, the more it leans about.
            var lean = Math.sin(drift * 1.6) * Math.min(5, top) * 0.35 + thud / h * 7 * c.side;
            return {
                look: { y: -top * h - h * 0.05, pitch: -13 + 5 * Math.sin(drift * 0.6), yaw: c.side * (24 * Math.cos(top * 1.05)), zoom: 1 },
                poses: s.things.map(function (it) {
                    if (it.base !== undefined)
                        return top > 4 ? null : { m: M(0, h * (0.545 + 0.105 * it.base) + thud, 0) };
                    if (it.foot)
                        return top > 3.6 ? null : { m: M(-c.side * c.W * 0.46, h * 0.71, -h * 1.6) };
                    if (it.mast !== undefined) {
                        var tall = it.mast + Math.floor(Math.max(0, top - 2));
                        return { m: chain(M(-c.side * c.W * 0.46, h * (0.1 - tall), -h * 1.6), Z(it.slant || 0)) };
                    }
                    var age = now - c.t[it.i] + 0.42;
                    if (age <= 0 || it.i < top - 3.4)
                        return null;
                    var u = hold(age / 0.42), away = Math.max(0, age - 0.44), x = (rnd(it.i, c.seed) - 0.5) * h * 0.34;
                    var y = -it.i * h - (1 - soft(u)) * c.H * 0.95 + thud * (it.i === c.n ? 0 : 1);
                    // It hangs from far above and swings, till it stands.
                    var hang = u < 1 ? (it.i % 2 ? 1 : -1) * 15 * (1 - u) * Math.cos(age * 9) : 0;
                    var pivot = chain(M(x, y - h * 0.48 - c.H * 0.4, 0), Z(hang), M(0, c.H * 0.4, 0));
                    var turn = (rnd(it.i, 5) - 0.5) * 16 + (1 - u) * 50 * (it.i % 2 ? 1 : -1);
                    pivot = chain(M(0, c.H * 0.1, 0), Z(lean * it.i / 6), M(0, -c.H * 0.1, 0), pivot);
                    if (it.cable)
                        return { m: chain(pivot, M(0, -c.H * 0.8 - away * away * c.H * 5, 1)), a: 1 - hold(away * 1.6) };
                    if (it.hook)
                        return { m: chain(pivot, M(0, -h * 0.06 - away * away * c.H * 5, 2)), a: 1 - hold(away * 1.6) };
                    return { m: chain(pivot, M(0, h * 0.48, 0), Y(turn)) };
                })
            };
        }
    },

    // A lift: up a floor, the doors slide open, and there is the word.
    lift: {
        gather: 0.95,
        face: "heavy",
        build: function (c) {
            var w = c.W * 0.6, h = c.U * 0.56, things = [];
            each(c, function (i) {
                things.push({ kind: "word", word: i, size: sized(c, i, w * 0.88, h * 0.5), i: i, role: 0 });
                [-1, 1].forEach(function (side) { things.push({ kind: "panel", w: w / 2, h: h, ink: 0.94, i: i, role: 1, side: side, radius: 0, inner: true }); });
                things.push({ kind: "panel", w: w * 1.04, h: h * 1.07, line: 0.012, ink: 1, i: i, role: 2, radius: 0 });
                for (var k = 0; k < 3; k++)
                    things.push({ kind: "panel", w: w * 1.5, h: h * 0.02, ink: 0.35, i: i, role: 3, k: k });
            });
            // Over each door a row of lamps, one a floor.
            each(c, function (i) {
                for (var k = 0; k < Math.min(c.n, 7); k++)
                    things.push({ kind: "disc", w: h * 0.05, h: h * 0.05, ink: 0.3, i: i, role: 4, k: k, x: (k - (Math.min(c.n, 7) - 1) / 2) * h * 0.11 });
            });
            return { things: things, w: w, h: h };
        },
        frame: function (c, s, now, drift) {
            var P = s.h * 1.55, up = steps(c, now, function (i) { return i; }, 0.42, 0.42), jolt = 0;
            for (var i = 0; i < c.n; i++)
                jolt += swing(now - c.t[i], 3, 9) * s.h * 0.05;
            return {
                look: { y: -up * P + jolt, yaw: c.side * (16 * Math.sin(now * 0.9 + 0.5)), pitch: 5 * Math.sin(now * 0.7), zoom: 1 + 0.07 * Math.sin(now * 0.8) },
                poses: s.things.map(function (it) {
                    if (Math.abs(it.i - up) > 1.3)
                        return null;
                    var open = out((now - c.t[it.i] + 0.1) / 0.3), shut = it.i + 1 < c.n ? soft((now - c.t[it.i + 1] + 0.56) / 0.16) : 0;
                    var gap = open * (1 - shut), y = -it.i * P;
                    if (it.role === 0)
                        return gap <= 0.01 ? null : { m: chain(M(0, y, -s.h * 0.55 * (1 - 0.8 * gap)), S(0.7 + 0.3 * gap)), a: hold(gap * 2) };
                    if (it.role === 4)
                        return { m: M(it.x, y - s.h * 0.6, 2), ink: Math.min(6, Math.round(up)) === it.k ? 1 : 0.3 };
                    // Each door folds away behind its own side.
                    if (it.role === 1)
                        return { m: chain(M(it.side * s.w / 2, y, 0), wide(Math.max(0.05, 1 - 0.95 * gap), 1), M(-it.side * s.w / 4, 0, 0)) };
                    return it.role === 2 ? { m: M(0, y, 2) } : { m: M(0, y - P / 2 + (it.k - 1) * s.h * 0.1, 0) };
                })
            };
        }
    },

    // Blank blocks come down a belt, and a hammer beats the word into each.
    factory: {
        gather: 0.85,
        face: "heavy",
        build: function (c) {
            var h = c.U * 0.32, w = c.W * 0.46, things = [];
            each(c, function (i) { things.push({ kind: "box", w: w, h: h, d: h * 0.9, word: i, size: sized(c, i, w * 0.84, h * 0.62), ink: 1, i: i, role: 0, inner: true }); });
            things.push({ kind: "box", w: w * 0.9, h: h * 0.24, d: h * 0.8, ink: 0.8, role: 1, stripes: 9 }, { kind: "box", w: w * 0.13, h: c.H, d: w * 0.13, ink: 0.5, role: 2 });
            things.push({ kind: "box", w: c.W * 3.4, h: h * 0.06, d: h * 1.15, ink: 0.55, role: 3 });
            for (var k = 0; k < 13; k++)
                things.push({ kind: "disc", w: h * 0.26, h: h * 0.26, ink: 0.8, role: 4, k: k, spoke: true });
            // The frame the hammer runs in, a lamp on it, and sparks.
            [-1, 1].forEach(function (side) { things.push({ kind: "box", w: h * 0.12, h: c.H * 1.8, d: h * 0.12, ink: 0.45, role: 5, x: side * w * 0.62, y: 0, z: -h * 0.72 }, { kind: "box", w: h * 0.09, h: h * 0.14, d: h * 0.55, ink: 0.6, role: 5, x: side * (w * 0.065 + h * 0.06), y: -h * 1.62, z: -h * 0.23 }); });
            things.push({ kind: "box", w: w * 1.5, h: h * 0.14, d: h * 0.14, ink: 0.45, role: 5, x: 0, y: -h * 1.62, z: -h * 0.58 }, { kind: "disc", w: h * 0.16, h: h * 0.16, ink: 0.3, role: 6 });
            for (var q = 0; q < 10; q++)
                things.push({ kind: "disc", w: h * 0.05, h: h * 0.05, ink: 1, role: 7, k: q, fine: true });
            return { things: things, h: h, w: w };
        },
        frame: function (c, s, now, drift) {
            var h = s.h, w_ = s.w, P = s.w * 1.32, go = steps(c, now, function (i) { return i; }, 0.34, 0.4), hit = 0, down = 0;
            for (var i = 0; i < c.n; i++) {
                var a = now - c.t[i];
                down = Math.max(down, a < 0 ? into(1 + a / 0.11) : 1 - out(a / 0.3));
                hit += swing(a, 4, 11);
            }
            down = now < c.t[0] - 0.11 ? 0 : down;
            return {
                look: { yaw: c.side * (26 - 44 * share(c, now)), pitch: -16 + 6 * Math.sin(now * 0.8), y: -h * 0.18 + hit * h * 0.07, zoom: 1 + 0.03 * hit },
                poses: s.things.map(function (it) {
                    if (it.role === 0) {
                        var off = it.i - go;
                        if (off > 1.9 || off < -1.9)
                            return null;
                        var age = now - c.t[it.i], flat = age > 0 ? 0.26 * Math.exp(-9 * age) * Math.cos(24 * age) : 0;
                        return { m: chain(M(off * P, h * 0.5, 0), wide(1 + flat * 0.4, 1 - flat, 1 + flat * 0.4), M(0, -h * 0.5, 0)), text: age > -0.01 ? 1 : 0 };
                    }
                    if (it.role === 5)
                        return { m: M(it.x, it.y, it.z) };
                    if (it.role === 6)
                        return { m: M(w_ * 0.62, -h * 1.62, -h * 0.5), ink: 0.3 + 0.7 * hold(down * 1.5) };
                    if (it.role === 7) {
                        var since = 9;
                        for (var j = 0; j < c.n; j++)
                            if (now >= c.t[j])
                                since = now - c.t[j];
                        if (since > 0.5)
                            return null;
                        var side = it.k % 2 ? 1 : -1, fast = 1.2 + 1.8 * rnd(it.k, 41);
                        return { m: M(side * (w_ * 0.52 + fast * since * h * 1.5), -h * 0.5 + (-2.6 * fast * since + 9 * since * since) * h * 0.6, h * (0.4 - 0.7 * rnd(it.k, 42))), a: 1 - since * 2 };
                    }
                    if (it.role < 3) {
                        var y = -h * 0.63 - (1 - down) * h * 0.75;
                        return { m: M(0, it.role === 1 ? y : y - c.H * 0.5 - h * 0.13, 0) };
                    }
                    return it.role === 3 ? { m: M(0, h * 0.545, 0) } : { m: chain(M((it.k - 6) * h * 0.62, h * 0.72, h * 0.6), Z(-go * P / (h * 0.13) * 57)) };
                })
            };
        }
    },

    // A wall of drums, all spinning, and each stops at its word.
    slots: {
        face: "heavy",
        build: function (c) {
            var fit = block(c, c.W * 0.74, c.H * 0.7, { gap: 0.55, lead: 1.5, maxSize: c.H * 0.2 });
            return { fit: fit, things: each(c, function (i) {
                // So thick that it can turn between the rows over and under it.
                var p = fit.words[i], h = Math.min(p.h * 0.86, p.size * 1.04);
                return { kind: "box", w: p.w + p.size * 0.42, h: h, d: h, word: i, size: p.size * Math.min(1, 0.92), ink: 1, i: i, x: p.x + p.w / 2 - fit.width / 2, y: p.y + p.h / 2 - fit.height / 2,
                    others: [(i + 1) % c.n, (i + 2) % c.n, (i + 3) % c.n] };
            }) };
        },
        frame: function (c, s, now, drift) {
            var u = share(c, now);
            return {
                look: { yaw: c.side * (-27 + 52 * u), pitch: 9 * Math.cos(u * 4), roll: c.side * (2 - 4 * u), zoom: 0.95 + 0.1 * Math.sin(u * 3) },
                poses: s.things.map(function (it) {
                    var age = now - c.t[it.i] + 0.3 + 0.35 * c.quick, start = hold((now + 0.7) * 3 - it.i * 0.12), turn;
                    if (start <= 0)
                        return null;
                    // Full speed, then brought up short at a whole turn.
                    if (age < 0)
                        turn = age * 900;
                    else
                        turn = 270 * (1 - Math.pow(1 - hold(age / 0.6), 2)) * 1 - 270 + 13 * swing(age - 0.42, 3, 7) + 270 * (age >= 0.6 ? 0 : 0);
                    if (age < 0)
                        turn -= 270;
                    var kick = 0;
                    for (var k = 0; k < c.n; k++)
                        kick += swing(now - c.t[k] - 0.05 * Math.abs(k - it.i), 2.6, 6) * Math.exp(-0.5 * Math.abs(k - it.i));
                    return { m: chain(M(it.x, it.y, (kick * 0.7 - (1 - start) * 5) * it.h), X(-turn)), fog: 1 - start };
                })
            };
        }
    },

    // A big wheel brings its cabins down, one a word.
    wheel: {
        gather: 0.75,
        face: "serifBold",
        build: function (c) {
            var R = c.H * 0.95, back = c.U * 0.115, h = c.U * 0.27, thin = Math.max(2, c.U * 0.004);
            // The rim's own line runs just inside its edge: there everything is fixed.
            var hold_ = R * 0.994, things = [{ kind: "disc", w: R * 2, h: R * 2, line: 0.006, ink: 0.75, role: 3, z: -back }, { kind: "disc", w: R * 1.7, h: R * 1.7, line: 0.004, ink: 0.4, role: 3, z: -back },
                { kind: "disc", w: R * 0.16, h: R * 0.16, ink: 0.9, role: 3, z: -back }];
            for (var k = 0; k < 8; k++)
                things.push({ kind: "panel", w: thin, h: hold_, ink: 0.5, role: 1, k: k, radius: 0 });
            each(c, function (i) {
                var size = sized(c, i, c.W * 0.4, h * 0.51);
                // An axle comes out of the rim where a spoke ends, and the cabin hangs from it.
                things.push({ kind: "box", w: h * 0.075, h: h * 0.075, d: back, ink: 0.7, i: i, role: 5 }, { kind: "disc", w: h * 0.15, h: h * 0.15, ink: 0.95, i: i, role: 6, over: 40 },
                    { kind: "panel", w: thin * 1.6, h: h * 0.44, ink: 0.8, i: i, role: 2, y: h * 0.22, radius: 0 }, { kind: "box", w: size * c.em[i] + h * 0.6, h: h, d: h * 0.8, word: i, size: size, ink: 1, i: i, role: 0, y: h * 0.9, inner: true });
            });
            // A light at the end of every spoke, and halfway between.
            for (var q = 0; q < 16; q++)
                things.push({ kind: "disc", w: R * 0.035, h: R * 0.035, ink: 0.9, role: 4, k: q, over: 10 });
            return { things: things, R: R, hold: hold_, back: back, h: h };
        },
        frame: function (c, s, now, drift) {
            var go = steps(c, now, function (i) { return i; }, 0.7), was = steps(c, now - 0.1, function (i) { return i; }, 0.7), cy = -s.R - s.h * 0.9;
            // The cabins trail behind as it moves, and swing out after.
            var trail = (go - was) * 34, u = share(c, now);
            for (var i = 1; i < c.n; i++)
                trail += swing(now - c.t[i] + 0.1, 0.9, 1.8) * -6;
            // Rim, spokes, lights and cabins all turn as one: a spoke for every cabin.
            function rim(turns, z) { return chain(M(0, cy, z), Z((go - turns) * 45 * c.side)); }
            function taken(spoke) {
                for (var i = spoke; i < c.n; i += 8)
                    if (Math.abs(i - go) <= 2.6)
                        return true;
                return false;
            }
            return {
                look: { yaw: c.side * (34 - 60 * u), pitch: 7 - 12 * u, y: -s.h * 0.18, zoom: 0.94 + 0.1 * u, roll: c.side * -2 },
                poses: s.things.map(function (it) {
                    if (it.role === 3)
                        return { m: M(0, cy, it.z) };
                    // Where a cabin hangs, its axle is the dot.
                    if (it.role === 4 && it.k % 2 === 0 && taken(it.k / 2))
                        return null;
                    if (it.role === 4)
                        return { m: chain(rim(it.k / 2, -s.back + 1), M(0, s.hold, 0)), ink: (it.k + Math.floor(drift * 3)) % 2 ? 0.95 : 0.4 };
                    if (it.role === 1)
                        return { m: chain(rim(it.k, -s.back), M(0, s.hold / 2, 0)) };
                    var off = it.i - go;
                    if (Math.abs(off) > 2.6)
                        return null;
                    var fog = 1 - hold(2.7 - Math.abs(off)), at = Folio.carried(rim(it.i, 0), 0, s.hold, 0);
                    if (it.role > 4)
                        return { m: M(at.x, at.y, it.role === 5 ? -s.back / 2 : 1), fog: fog };
                    return { m: chain(M(at.x, at.y, 0), Z(trail * c.side + 2 * Math.sin(drift * 1.7 + it.i)), M(0, it.y, 0)), fog: fog };
                })
            };
        }
    },

    // A cabinet: each word is the front of a drawer that shoots out.
    drawers: {
        face: "plain",
        build: function (c) {
            var fit = block(c, c.W * 0.8, c.H * 0.76, { gap: 0.62, lead: 1.75, maxSize: c.H * 0.17 });
            return { fit: fit, things: each(c, function (i) {
                var p = fit.words[i];
                return { kind: "box", w: p.w + p.size * 0.56, h: p.h * 0.95, d: c.U * 0.42, word: i, size: p.size * 0.95, ink: 1, i: i, dim: 0.42, inner: true, x: p.x + p.w / 2 - fit.width / 2, y: p.y + p.h / 2 - fit.height / 2 };
            }) };
        },
        frame: function (c, s, now, drift) {
            var it_ = s.things, u = share(c, now), pull = 0.42 * (1 - 0.4 * c.quick);
            return {
                look: { x: steps(c, now, function (i) { return it_[i].x * pull; }, 0.6), y: steps(c, now, function (i) { return it_[i].y * pull; }, 0.6), z: c.U * 0.1,
                    yaw: c.side * (-32 + 58 * u), pitch: -2 + 9 * Math.sin(u * 3.1) * (c.seed % 2 ? 1 : -1), zoom: 1.02 },
                poses: s.things.map(function (it) {
                    var age = now - c.t[it.i] + 0.1, here = spring(age, 1.9, 6), past = it.i + 1 < c.n ? soft((now - c.t[it.i + 1]) / 0.6) : 0;
                    var come = out((now + 0.9) / 0.7 - it.i * 0.05);
                    return come <= 0 ? null : { m: M(it.x, it.y, -c.U * 0.21 + here * Math.min(c.U * 0.26, it.h * 0.66) * (1 - 0.65 * past) - (1 - come) * c.H), fog: 1 - come };
                })
            };
        }
    },

    // Swing doors with the word across both, and the view goes through them.
    gates: {
        gather: 0.85,
        face: "heavy",
        build: function (c) {
            var h = c.U * 0.62, things = [];
            each(c, function (i) {
                var size = sized(c, i, c.W * 0.66, h * 0.54), w = Math.max(h * 1.1, size * c.em[i] + h * 0.35);
                [-1, 1].forEach(function (side) { things.push({ kind: "panel", w: w / 2, h: h, word: i, size: size, half: side, ink: 1, i: i, side: side, full: w, radius: 0, inner: true }); });
                things.push({ kind: "panel", w: w * 1.05, h: h * 1.09, line: 0.014, ink: 0.8, i: i, frame: true, radius: 0 });
            });
            return { things: things, h: h, D: c.W * 0.8 };
        },
        frame: function (c, s, now, drift) {
            var go = steps(c, now, function (i) { return i; }, 0.5, 0.3);
            return {
                look: { z: -go * s.D, yaw: c.side * 11 * Math.sin(now * 1.1), pitch: 5 * Math.sin(now * 0.8 + 1), roll: 4 * Math.sin(now * 0.9 + c.seed) },
                poses: s.things.map(function (it) {
                    var off = it.i - go, age = now - c.t[it.i] + 0.16;
                    if (off > 1.6 || off < -0.95 || now < -0.8)
                        return null;
                    var next = it.i + 1 < c.n ? now - c.t[it.i + 1] + 0.34 : -1;
                    // Knocked as it is sung, thrown open as the view comes through.
                    var open = 118 * spring(next, 0.9, 4) + 13 * swing(age, 2.1, 4), z = -it.i * s.D, a = hold(1.2 * (off + 0.95) * 2), fog = 1 - hold(1.6 - off);
                    if (it.frame)
                        return { m: M(0, 0, z - 2), a: a, fog: fog };
                    return { m: chain(M(it.side * it.full / 2, 0, z), Y(it.side * open), M(-it.side * it.full / 4, 0, 0)), a: a, fog: fog, text: age > 0 || off < 0.6 ? 1 : 0.5 };
                })
            };
        }
    },

    // A town grows, a house a word, and the view flies from roof to roof.
    city: {
        gather: 0.75,
        face: "heavy",
        build: function (c) {
            var things = [], at = [], x = 0, U = c.U;
            each(c, function (i) {
                var size = sized(c, i, c.W * 0.5, U * (c.rows[i] > 1 ? 0.27 : 0.2)), w = size * c.em[i] + U * 0.16, h = U * (0.75 + 0.75 * rnd(i, c.seed)), z = (rnd(i, 9) - 0.5) * U * 0.8;
                at.push({ x: x + w / 2, top: U * 0.7 - h, z: z, tall: h });
                things.push({ kind: "box", w: w, h: h, d: U * 0.36, ink: 1, i: i, x: x + w / 2, z: z, role: 0, windows: [Math.max(3, Math.round(w / U / 0.13)), Math.max(1, Math.round((h - size * (c.rows[i] > 1 ? 2.6 : 1.6)) / U / 0.15))], below: Math.min(0.9, size * (c.rows[i] > 1 ? 2.35 : 1.45) / h) });
                things.push({ kind: "word", word: i, size: size, over: 40, tone: 0, i: i, x: x + w / 2, z: z + U * 0.182, y: U * 0.7 - h + size * (c.rows[i] > 1 ? 1.3 : 0.85), role: 1 });
                x += w + U * 0.12;
            });
            // Smaller ones behind, each as far back as it takes to stand free.
            var stood = things.filter(function (it) { return it.role === 0; });
            stood.slice().forEach(function (big, i) {
                for (var k = 0; k < 3; k++) {
                    var n = i * 3 + k, lh = U * (0.2 + 0.7 * rnd(n, 21)), lw = U * (0.14 + 0.16 * rnd(n, 22)), ld = U * 0.18, lx = big.x - big.w / 2 + big.w * rnd(n, 24), lz = big.z - U * (0.45 + 0.6 * rnd(n, 25));
                    while (stood.some(function (it) { return Math.abs(it.x - lx) < (it.w + lw) / 2 + 2 && Math.abs(it.z - lz) < (it.d + ld) / 2 + 2; }))
                        lz -= U * 0.08;
                    var one = { kind: "box", w: lw, h: lh, d: ld, ink: 0.3 + 0.2 * rnd(n, 23), i: i, x: lx, z: lz, role: 0, late: 0.06 * k, windows: [2 + Math.round(2 * rnd(n, 26)), Math.max(2, Math.round(lh / U / 0.13))], below: 0.06 };
                    stood.push(one);
                    things.push(one);
                }
            });
            return { things: things, at: at, ground: U * 0.7 };
        },
        frame: function (c, s, now, drift) {
            var u = share(c, now);
            return {
                look: { x: steps(c, now, function (i) { return s.at[i].x; }, 0.75), y: steps(c, now, function (i) { return s.at[i].top + c.U * 0.12; }, 0.75), z: steps(c, now, function (i) { return s.at[i].z; }, 0.75) + c.U * 0.18,
                    yaw: c.side * (30 * Math.cos(u * 3.6)), pitch: -20 - 9 * Math.sin(u * 5), zoom: 0.98 },
                poses: s.things.map(function (it) {
                    var age = now - c.t[it.i] + 0.24 - (it.late || 0), up = spring(age, 1.35, 5.5);
                    if (age <= 0)
                        return null;
                    if (it.role === 1)
                        return { m: M(it.x, s.ground - s.at[it.i].tall * up + it.y - s.ground + s.at[it.i].tall, it.z), a: hold((up - 0.72) * 5) * hold(age * 6 - 0.4) };
                    return { m: chain(M(it.x, s.ground, it.z), wide(1, Math.max(0.01, up)), M(0, -it.h / 2, 0)) };
                })
            };
        }
    },

    // Words land on either end of a beam, and it tips with their weight.
    balance: {
        face: "heavy",
        build: function (c) {
            var h = c.U * 0.17, arm = c.W * 0.23, load = [0, 0], things = [], pull = [], rows = 0, before = 0;
            each(c, function (i) {
                var end = (i + (c.side > 0 ? 0 : 1)) % 2, size = sized(c, i, c.W * 0.29, h * 0.68), w = size * c.em[i] + h * 0.4;
                things.push({ kind: "box", w: w, h: h * 0.95, d: h * 1.1, word: i, size: size, ink: i % 4 > 1 ? 0.86 : 1, i: i, x: (end ? 1 : -1) * arm, row: load[end], role: 0 });
                load[end]++;
                before += (end ? 1 : -1) * (1.3 + w / c.W);
                pull.push(Math.max(-15, Math.min(15, before * 8.5)));
                rows = Math.max(rows, load[end]);
            });
            things.push({ kind: "box", w: c.W * 0.84, h: h * 0.13, d: h * 0.9, ink: 0.7, role: 1 }, { kind: "box", w: h * 0.8, h: h * 0.8, d: h * 0.7, ink: 0.85, role: 2 }, { kind: "box", w: h * 2.6, h: h * 0.14, d: h * 1.5, ink: 0.55, role: 3 });
            [-1, 1].forEach(function (end) { things.push({ kind: "box", w: h * 0.07, h: h * 0.27, d: h * 0.9, ink: 0.7, role: 4, x: end * c.W * 0.414 }); });
            return { things: things, h: h, pull: pull, rows: rows };
        },
        frame: function (c, s, now, drift) {
            var tip = 1.4 * Math.sin(drift * 1.4), h = s.h, u = share(c, now), beam = h * 1.5;
            for (var i = 0; i < c.n; i++)
                tip += (s.pull[i] - (i ? s.pull[i - 1] : 0)) * spring(now - c.t[i], 0.75, 2.6);
            var frame = chain(M(0, beam, 0), Z(tip)), tall = steps(c, now, function (i) { return s.things[i].row; }, 0.7);
            return {
                look: { y: beam - h * 0.4 - tall * h * 0.5, yaw: c.side * (28 - 54 * u), pitch: -12 + 5 * Math.sin(now * 0.8), zoom: 1.1 - 0.06 * tall },
                poses: s.things.map(function (it) {
                    if (it.role === 1)
                        return { m: frame };
                    if (it.role === 2)
                        return { m: chain(M(0, beam + h * 0.645, 0), Z(45)) };
                    if (it.role === 3)
                        return { m: M(0, beam + h * 1.29, 0) };
                    if (it.role === 4)
                        return { m: chain(frame, M(it.x, -h * 0.203, 0)) };
                    var age = now - c.t[it.i] + 0.3;
                    if (age <= 0)
                        return null;
                    var u = hold(age / 0.3), hop = 0;
                    // A landing on the other end throws these up a little.
                    for (var k = it.i + 1; k < c.n; k++)
                        hop += (k - it.i) % 2 ? Math.max(0, swing(now - c.t[k], 1.5, 5)) * h * 0.5 : 0;
                    return { m: chain(frame, M(it.x, -h * (0.56 + it.row) - (1 - into(u)) * c.H * 0.8 - hop, 0), Z((1 - u) * (it.x > 0 ? 24 : -24))), a: hold(age * 7) };
                })
            };
        }
    },

    // The word sung is the sun; it becomes a planet when the next one comes.
    orbit: {
        gather: 0.75,
        face: "serifBold",
        build: function (c) {
            var things = [0, 1, 2].map(function (k) { return { kind: "disc", w: c.W * (0.8 + 0.1 * k), h: c.W * (0.8 + 0.1 * k), line: 0.004, ink: 0.45 - 0.1 * k, k: k }; });
            each(c, function (i) { things.push({ kind: "word", word: i, size: sized(c, i, c.W * 0.42, c.U * 0.3), i: i }); });
            for (var q = 0; q < 16; q++)
                things.push({ kind: "disc", w: c.U * (0.006 + 0.008 * rnd(q, 51)), h: c.U * (0.006 + 0.008 * rnd(q, 51)), ink: 0.8, star: q, fine: true });
            return { things: things };
        },
        frame: function (c, s, now, drift) {
            var u = share(c, now), tilt = 54 + 8 * Math.sin(now * 0.6);
            return {
                look: { pitch: 0, roll: c.side * (-13 + 20 * u), yaw: 6 * Math.sin(now * 0.7), zoom: 0.95 + 0.08 * u },
                poses: s.things.map(function (it) {
                    if (it.star !== undefined)
                        return { m: M((rnd(it.star, 52) - 0.5) * c.W * 1.7, (rnd(it.star, 53) - 0.5) * c.H * 1.6, -c.W * 0.5), a: 0.45 + 0.4 * Math.sin(drift * 2 + it.star * 1.9) };
                    if (it.k !== undefined)
                        return { m: chain(X(tilt), Z(drift * 14)), a: out((now + 0.4 - it.k * 0.12) / 0.8) };
                    var age = now - c.t[it.i] + 0.16, off = it.i + 1 < c.n ? soft((now - c.t[it.i + 1] + 0.36) / 0.5) : 0;
                    if (age <= 0)
                        return null;
                    var r = c.W * (0.4 + 0.05 * (it.i % 3)) * off, a = (it.i % 2 ? 0.35 : 3.5) + 0.7 * (it.i % 3) + Math.max(0, now - (c.t[it.i + 1] || 0)) * (0.62 - 0.12 * (it.i % 3)), k = tilt * Math.PI / 180;
                    var x = r * Math.cos(a) * c.side, flat = r * Math.sin(a), born = spring(age, 1.6, 6);
                    // Round the back it is small and pale, round the front it comes by near.
                    return { m: chain(M(x, flat * Math.cos(k), flat * Math.sin(k)), S(Math.max(0.01, born * (1 - 0.68 * Math.sqrt(off))))), // Out of the way of the next word, and there again once it is on its way round.
                        a: hold(age * 8) * (1 - off * (0.3 + 0.25 * (0.5 - 0.5 * Math.sin(a)))) * Math.max(1 - off * 5, hold((off - 0.86) * 7.2)) };
                })
            };
        }
    },

    // The line is set up like skittles, and the last word bowls it over.
    strike: {
        face: "heavy",
        build: function (c) {
            var fit = block(c, c.W * 0.72, c.H * 0.68, { lead: 1.3, gap: 0.5, maxSize: c.H * 0.19 });
            return { fit: fit, things: each(c, function (i) {
                var p = fit.words[i], last = i === c.n - 1 && c.n > 2, size = last ? sized(c, i, c.W * 0.66, c.U * 0.4) : p.size * 0.96;
                return { kind: "box", w: size * c.em[i] + size * 0.36, h: size * 1.12, d: size * 0.5, rest: (size + p.size) * 0.25 + c.U * 0.02, word: i, size: size, ink: 1, i: i, last: last, x: p.x + p.w / 2 - fit.width / 2, y: p.y + p.h / 2 - fit.height / 2 };
            }) };
        },
        frame: function (c, s, now, drift) {
            var hit = c.n > 2 ? now - c.t[c.n - 1] - 0.05 : -9, u = share(c, now), shake = swing(hit, 7, 6);
            return {
                look: { yaw: c.side * (22 - 34 * u), pitch: -9 + 6 * Math.sin(now * 0.7), roll: shake * 4, x: shake * c.U * 0.03, zoom: 1 + 0.08 * Math.max(0, swing(hit, 1, 4)) },
                poses: s.things.map(function (it) {
                    var age = now - c.t[it.i] + 0.2;
                    if (it.last) {
                        if (age <= -0.2)
                            return null;
                        var f = hold((age + 0.2) / 0.45);
                        return { m: chain(M(0, 0, (1 - f) * c.W * 0.72 + it.rest), Z((1 - f) * 200 * c.side + 3 * swing(hit, 1.6, 3)), S(1 + 0.12 * swing(hit, 2, 5))), a: hold(f * 6) };
                    }
                    if (age <= 0)
                        return null;
                    var y = it.y - (1 - bounce(age / 0.5)) * c.H * 0.7, m = [M(it.x, y, it.d * 1.15 * (1 - soft((age - 0.42) / 0.1))), Y(8 * Math.sin(drift * 1.3 + it.i))];
                    if (hit > 0) {
                        // Off it flies, away from the middle and down.
                        var g = Math.min(1.6, hit), dx = it.x / c.W * 3 + (it.x > 0 ? 0.15 : -0.15), dy = it.y / c.H * 1.5 - 0.75;
                        m = [M(it.x + dx * g * c.W, it.y + (dy * g + 1.9 * g * g) * c.H, -g * c.W * (0.3 + 0.8 * ((it.i * 3) % 7) / 7)), X(g * 420 * (rnd(it.i, 6) - 0.3)), Z(g * 380 * (dx > 0 ? 1 : -1))];
                    }
                    return { m: Folio.chain(m), a: hold(age * 6), fog: hold(hit * 1.3 - 0.5) };
                })
            };
        }
    },

    // A folded card that opens out, panel after panel.
    leporello: {
        gather: 0.55,
        face: "serifBold",
        build: function (c) {
            var h = c.U * 0.62;
            return { h: h, things: each(c, function (i) {
                var size = sized(c, i, c.W * 0.56, h * 0.42);
                return { kind: "panel", w: Math.max(h * 0.62, size * c.em[i] + h * 0.26), h: h, word: i, size: size, ink: i % 2 ? 0.09 : 1, edge: true, i: i, radius: 0 };
            }) };
        },
        frame: function (c, s, now, drift) {
            var at = [], m = null, go = 0;
            for (var i = 0; i < c.n; i++) {
                var age = now - c.t[i] + 0.2, fold = i % 2 ? 1 : -1, open = spring(age, 1.05, 4.6), rest = fold * (30 + 7 * Math.sin(drift * 1.3 + i));
                // Shut, it lies on the one before; the crease is at its near edge.
                var turn = i === 0 ? -fold * 0 + rest / 2 + 80 * (1 - open) : rest + fold * 74 * (1 - open);
                var half = s.things[i].w / 2, k = c.rtl ? -1 : 1;
                m = i === 0 ? Y(turn * k) : chain(m, M(s.things[i - 1].w / 2 * k, 0, 0), Y(turn * k), M(half * k, 0, 0.6));
                at.push(age <= 0 ? null : m);
            }
            function middle(i) { return Folio.carried(at[i] || at[Math.max(0, i - 1)] || Y(0), 0, 0, 0); }
            var u = share(c, now);
            return {
                look: { x: steps(c, now, function (i) { return middle(i).x; }, 0.55), z: steps(c, now, function (i) { return middle(i).z; }, 0.55), yaw: c.side * 13 * Math.cos(u * 5), pitch: -10 + 18 * u, zoom: 1.02 },
                poses: at.map(function (m, i) { return m && { m: m, a: hold((now - c.t[i] + 0.2) * (i ? 30 : 9)) }; })
            };
        }
    },

    // A turnstile: a push, and the next wing is there.
    turnstile: {
        gather: 0.7,
        face: "heavy",
        build: function (c) {
            var w = c.W * 0.6, h = c.U * 0.46, things = each(c, function (i) {
                return { kind: "panel", w: w, h: h, word: i, size: sized(c, i, w * 0.84, h * 0.62), ink: i % 2 ? 0.08 : 1, edge: true, i: i, radius: 0.03 };
            });
            things.push({ kind: "box", w: h * 0.09, h: h * 1.6, d: h * 0.09, ink: 0.8, post: true });
            return { things: things, w: w, h: h };
        },
        frame: function (c, s, now, drift) {
            var turn = 0, u = share(c, now);
            for (var i = 1; i < c.n; i++)
                turn += spring(now - c.t[i] + 0.26, 1.1, 5.2);
            return {
                look: { yaw: c.side * (11 - 16 * u) , pitch: -20 + 30 * u, roll: c.side * 3 * Math.sin(now), zoom: 0.98 },
                poses: s.things.map(function (it) {
                    var x = -s.w / 2 * c.side;
                    if (it.post)
                        return { m: M(x, 0, 0) };
                    var off = it.i - turn;
                    if (off > 1.6 || off < -2.4 || now < -0.4)
                        return null;
                    return { m: chain(M(x, 0, 0), Y(off * 90 * c.side), M((s.w / 2 + s.h * 0.05) * c.side, 0, 0)), a: hold((1.65 - off) * 4) * hold(2.6 * (1.45 + off)) * hold((now + 0.4) * 5) };
                })
            };
        }
    },

    // Cable cars come down out of the distance and by, on a cable that runs over
    // rollers on the arms of its towers.
    gondola: {
        gather: 0.95,
        face: "plain",
        build: function (c) {
            var h = c.U * 0.3, r = h * 0.08, thick = Math.max(2, h * 0.018), arm = h * 0.62;
            // One cable down and one back up, either side of the towers.
            var things = [{ kind: "panel", w: c.W * 11, h: thick, ink: 0.75, role: 2, z: 0, radius: 0 }, { kind: "panel", w: c.W * 11, h: thick, ink: 0.5, role: 2, z: -2 * arm, radius: 0 }];
            each(c, function (i) {
                var size = sized(c, i, c.W * 0.46, h * 0.58);
                // The rod, the clamp that has hold of the cable, and the car.
                things.push({ kind: "panel", w: thick * 1.5, h: h * 0.72, ink: 0.8, i: i, role: 1, y: h * 0.36, radius: 0 }, { kind: "box", w: h * 0.17, h: h * 0.1, d: h * 0.08, ink: 0.85, i: i, role: 1, y: 0, over: 30 },
                    { kind: "box", w: size * c.em[i] + h * 0.55, h: h, d: h * 0.8, word: i, size: size, ink: 1, i: i, role: 0, y: h * 1.2, inner: true });
            });
            // A tower halfway between any two: its mast, the arm across the top, and a pair
            // of rollers under each cable. In places from where the cable lies on them.
            for (var i = 0; i <= c.n; i++) {
                things.push({ kind: "box", w: h * 0.13, h: h * 9, d: h * 0.13, ink: 0.5, i: i, role: 3, x: 0, y: r * 2 + h * 4.5, z: -arm }, { kind: "box", w: h * 0.11, h: h * 0.09, d: arm * 2 + h * 0.1, ink: 0.6, i: i, role: 3, x: 0, y: r * 2.4, z: -arm });
                [0, -2 * arm].forEach(function (z) {
                    [-1, 1].forEach(function (side) { things.push({ kind: "disc", w: r * 2, h: r * 2, ink: 0.85, i: i, role: 3, x: side * r * 1.15, y: r + thick / 2, z: z, over: 40 }); });
                });
            }
            return { things: things, h: h };
        },
        frame: function (c, s, now, drift) {
            var h = s.h, D = c.W * 0.86, go = steps(c, now, function (i) { return i; }, 0.75, 0.62), was = steps(c, now - 0.09, function (i) { return i; }, 0.75, 0.62), u = share(c, now);
            var hang = (go - was) * 42;
            for (var i = 0; i < c.n; i++)
                hang -= swing(now - c.t[i], 0.95, 1.7) * 7;
            // The cable runs down towards the viewer.
            var line = chain(M(0, -h * 1.2, 0), Z(13 * c.side), Y(-52 * c.side)), across = Y(-52 * c.side);
            // As far off to its side, and level with it, as the arms of the towers reach.
            function beside(z) { var q = Folio.carried(across, 0, 0, z); return M(q.x, q.y, q.z); }
            // Cars and towers alike, or one would run into the other: along the cable, and
            // faster once by.
            function along(off) { return (off + Math.max(0, off - 0.35) * 1.1) * D * c.side; }
            return {
                look: { yaw: c.side * (9 - 24 * u), pitch: 6 - 13 * u, y: -h * 0.1, zoom: 1.02 },
                poses: s.things.map(function (it) {
                    if (it.role === 2)
                        return { m: chain(beside(it.z), line) };
                    var off = go - it.i + (it.role === 3 ? 0.5 : 0);
                    if (off < -2.3 || off > 1.3)
                        return null;
                    var x = along(off), fog = 1 - hold(2.3 + off);
                    if (it.role === 3) {
                        // It stands upright, square to the cable, whose slope the rollers follow.
                        var q = Folio.carried(line, x, 0, 0), foot = M(q.x, q.y, q.z);
                        if (it.kind === "disc")
                            return { m: chain(beside(it.z), foot, Z(13 * c.side), across, M(it.x, it.y, 0)), fog: fog };
                        return { m: chain(foot, across, M(it.x, it.y, it.z)), fog: fog };
                    }
                    var p = Folio.carried(line, x, 0, 0);
                    // The clamp stays on the cable; what hangs from it swings.
                    if (it.y === 0)
                        return { m: chain(line, M(x, 0, 0)), fog: fog };
                    return { m: chain(M(p.x, p.y, p.z), Z((hang + 2 * Math.sin(drift * 1.5 + it.i)) * c.side), M(0, it.y, 0), Y(-16 * c.side)), fog: fog };
                })
            };
        }
    },

    // A pop-up book: it opens, and the words stand up out of the page.
    popup: {
        face: "serifBold",
        build: function (c) {
            var fit = block(c, c.W * 0.72, c.H * 0.68, { lead: 1.1, gap: 0.5, maxSize: c.H * 0.2 }), rows = fit.words.length ? fit.words[c.n - 1].row + 1 : 1, things = [], w = c.W * 0.86, L = c.U * Math.min(0.34, 1.02 / rows), deep = L * (rows + 0.4);
            [-1, 1].forEach(function (side) { things.push({ kind: "panel", w: w / 2, h: deep, ink: 0.07, edge: true, side: side, role: 2, radius: 0, under: true }); });
            each(c, function (i) {
                var p = fit.words[i], x = p.x + p.w / 2 - fit.width / 2, z = (p.row - rows / 2 + 0.72) * L, h = p.size * 1.22, up = (rows - 1 - p.row) * Math.max(p.size * 0.5, p.size * 1.62 - L * 0.3);
                things.push({ kind: "panel", w: p.w + p.size * 0.3, h: h, ink: 1, i: i, x: x, z: z, role: 1, under: true, lift: 5, radius: 0, up: up });
                if (up > 0)
                    [-1, 1].forEach(function (side) { things.push({ kind: "panel", w: p.size * 0.09, h: up, ink: 0.62, i: i, x: x + side * p.w * 0.34, z: z, role: 3, up: up, radius: 0 }); });
                things.push({ kind: "panel", w: p.w + p.size * 0.3, h: h, word: i, size: p.size, ink: i % 2 ? 0.86 : 1, i: i, x: x, z: z, role: 0, up: up, radius: 0.06 });
            });
            return { things: things, w: w, L: L, deep: deep, tall: (rows - 1) * Math.max(fit.size * 0.5, fit.size * 1.62 - L * 0.3) };
        },
        frame: function (c, s, now, drift) {
            var open = spring(now + 0.75, 0.55, 4.4), u = share(c, now), floor = c.U * 0.2;
            return {
                look: { pitch: -25 + 7 * Math.sin(u * 4), yaw: c.side * (20 - 38 * u), y: floor - s.tall * 0.5 + c.U * 0.05, zoom: 0.84 + 0.07 * u },
                poses: s.things.map(function (it) {
                    if (it.role === 2)
                        return now < -0.75 ? null : { m: chain(M(0, floor, 0), Z(it.side * -82 * (1 - open)), M(it.side * s.w / 4, 0, 0), X(90)) };
                    var age = now - c.t[it.i] + 0.14 + 0.4 * c.quick, up = spring(age, 1.7, 5), flap = 5 * Math.sin(drift * 1.6 + it.i * 1.7), foot = it.role === 3 ? it.up / 2 : it.up + it.h / 2;
                    if (age <= 0)
                        return null;
                    for (var k = it.i + 1; k < c.n; k++)
                        flap += 12 * swing(now - c.t[k], 2, 5) * Math.exp(-0.6 * (k - it.i));
                    var tilt = 100 * (1 - up) - 12 + flap;
                    // Its shadow falls along the page behind it.
                    return it.role === 1 ? { m: chain(M(it.x + foot * 0.12 * up, floor - 1, it.z - foot * 0.1), X(90), M(0, -foot * 0.8, 0)), a: 0.17 * hold(up) }
                        : { m: chain(M(it.x, floor, it.z), X(tilt), M(0, -foot, 0)), a: hold(age * 8) };
                })
            };
        }
    },

    // Down a road at night, the words on the signs.
    highway: {
        gather: 1,
        face: "plain",
        build: function (c) {
            var h = c.U * 0.34, things = [];
            [-1, 1].forEach(function (side) { things.push({ kind: "panel", w: 5, h: c.W * 5, ink: 0.7, role: 3, x: side * c.W * 0.5, under: true }); });
            for (var k = 0; k < 9; k++)
                things.push({ kind: "panel", w: 8, h: c.W * 0.16, ink: 0.6, role: 2, k: k, under: true });
            each(c, function (i) {
                var size = sized(c, i, c.W * 0.5, h * 0.62), w = size * c.em[i] + h * 0.55, side = (i % 2 ? 1 : -1) * c.side;
                things.push({ kind: "panel", w: w * 0.02 + 4, h: h * 1.4, ink: 0.6, i: i, side: side, role: 1 }, { kind: "panel", w: w, h: h, word: i, size: size, ink: 1, i: i, side: side, role: 0, radius: 0.1, inner: true });
            });
            // Lamps along both sides.
            for (var q = 0; q < 4; q++)
                [-1, 1].forEach(function (side) { things.push({ kind: "panel", w: h * 0.05, h: h * 2.7, ink: 0.4, role: 4, k: q, side: side, fine: true, radius: 0 }, { kind: "panel", w: h * 0.5, h: h * 0.07, ink: 0.75, role: 5, k: q, side: side, fine: true, radius: 0.4 }); });
            return { things: things, h: h, D: c.W * 0.95 };
        },
        frame: function (c, s, now, drift) {
            // Never stops: slower at a sign, quicker in between.
            var go = steps(c, now, function (i) { return i; }, 0.9, 0.66) + 0.16 * (now - steps(c, now, function (i) { return c.t[i]; }, 0.9, 0.66)), h = s.h, road = h * 1.35;
            function off(i) { return (i % 2 ? 1 : -1) * c.side * c.W * 0.3; }
            var lane = steps(c, now, off, 0.7);
            return {
                look: { x: lane * 0.92, z: -go * s.D, y: h * 0.08, yaw: lane / c.W * 15, roll: lane / c.W * -11, pitch: -5 },
                poses: s.things.map(function (it) {
                    if (it.role === 3)
                        return { m: chain(M(it.x, road, -go * s.D - c.W * 1.2), X(90)) };
                    if (it.role > 3) {
                        var far_ = c.W * 0.85, z_ = -(it.k - 0.3) * far_ + (go * s.D) % far_;
                        return { m: M(it.side * (c.W * 0.62 - (it.role === 5 ? h * 0.22 : 0)), road - h * (it.role === 5 ? 2.68 : 1.35), -go * s.D + z_), a: hold(3.2 - it.k + ((go * s.D) % far_) / far_) * hold((0.75 * c.W - z_) / c.W * 4) };
                    }
                    if (it.role === 2) {
                        var gap = c.W * 0.42, z = -((it.k + 1 - 2) * gap) + (go * s.D) % gap;
                        return { m: chain(M(0, road, -go * s.D + z), X(90)), a: hold(1.2 - it.k * 0.12) };
                    }
                    var far = it.i - go;
                    if (far > 2.6 || far < -0.85)
                        return null;
                    // Swept outward as it goes by, not through the viewer.
                    var pole = M(off(it.i) * (1 + 1.3 * soft(-far / 0.7)), 0, -it.i * s.D), a = hold((far + 0.85) * 8), rattle = 5 * swing(now - c.t[it.i], 3.4, 4);
                    return { m: chain(pole, it.role ? M(0, h * 0.68, -3) : Z(rattle), Y(it.side * -12)), a: a, fog: 1 - hold(2.6 - far) };
                })
            };
        }
    },

    // A record turns, and the word at the needle stands up out of the groove.
    record: {
        gather: 0.85,
        face: "heavy",
        build: function (c) {
            var R = c.W * 0.44, rings = [], strobe = [];
            // Grooves in bands, the gaps between the songs, and the label with its print.
            [0.985, 0.93, 0.915, 0.86, 0.845, 0.79, 0.735, 0.68, 0.665, 0.61, 0.555, 0.5, 0.485, 0.43, 0.38].forEach(function (k, n) { rings.push([0.5, 0.5, k, k, [2.24, 2.15][n % 2], 1]); });
            rings.push([0.5, 0.5, 0.33, 0.33, 2.08, 1], [0.5, 0.5, 0.3, 0.3, 2.78, 1], [0.5, 0.5, 0.275, 0.275, 2.7, 1], [0.5, 0.415, 0.13, 0.022, -0.75], [0.5, 0.445, 0.08, 0.01, -0.5], [0.43, 0.5, 0.05, 0.05, -0.6, 1], [0.57, 0.5, 0.055, 0.01, -0.5], [0.57, 0.52, 0.04, 0.01, -0.5], [0.5, 0.57, 0.1, 0.01, -0.5], [0.5, 0.59, 0.07, 0.01, -0.5], [0.5, 0.5, 0.022, 0.022, 2.02, 1]);
            for (var q = 0; q < 40; q++)
                strobe.push([0.5 + 0.488 * Math.cos(q * Math.PI / 20), 0.5 + 0.488 * Math.sin(q * Math.PI / 20), 0.012, 0.012, 2.9, 1]);
            var things = [];
            function part(kind, w, h, d, x, y, z, ink, more) { things.push(Object.assign({ kind: kind, w: R * w, h: R * h, d: R * d, x: R * x, y: R * y, z: R * z, ink: ink, role: 6 }, more)); }
            // The deck, with a frame round its top, feet, and the record's cover behind it.
            part("box", 2.95, 0.15, 2.4, 0, 0.115, 0, 0.34, { under: true, lift: -2, tops: [[0.5, 0.5, -0.985, 0.98, 0.16], [0.5, 0.5, -0.975, 0.968, -0.3]], marks: [[0.5, 0.2, -1, 0.06, 0.4], [0.5, 0.86, -1, 0.1, -0.5], [0.08, 0.52, 0.9, 0.3, -0.6, 0.3], [0.08, 0.52, 0.66, 0.06, 0.9, 1]].concat(ups2(9, 0.52, 0.08, 0.36, -0.6, 0.8, 0.93)) });
            part("panel", 1.05, 1.05, 0, -0.95, -0.42, -1.32, 0.6, { under: true, lift: -1, fine: true, rx: -10, rz: -4, radius: 0, edge: true, marks: [[0.5, 0.56, 0.62, 0.62, -0.7, 1], [0.5, 0.56, 0.42, 0.42, 0.6, 1], [0.5, 0.56, 0.14, 0.14, -0.8, 1], [0.32, 0.1, 0.46, 0.05, -0.7], [0.24, 0.17, 0.3, 0.025, -0.5]] });
            things.push({ kind: "disc", w: R * 2.08, h: R * 2.08, ink: 0.55, role: 2, under: true, lift: 0, marks: [[0.5, 0.5, 0.965, 0.965, 2.12, 1]].concat(strobe) });
            things.push({ kind: "disc", w: R * 2, h: R * 2, ink: 0.13, edge: true, role: 2, under: true, lift: 1, marks: rings, needed: true });
            // The light on it stays where it is as it turns.
            things.push({ kind: "disc", w: R * 1.96, h: R * 1.96, line: 0.001, ink: 0.2, role: 7, under: true, lift: 2, fine: true, marks: [[0.5, 0.5, 0.98, 0.07, 0.07, 0.4, 38], [0.5, 0.5, 0.98, 0.03, 0.09, 0.6, 41], [0.5, 0.5, 0.96, 0.12, 0.05, 0.4, 30]] });
            // Start, the two speeds, a lamp, and the slider for the pitch.
            part("disc", 0.24, 0.24, 0, 1.22, 0.034, 0.94, 0.75, { role: 8, under: true, lift: 3, marks: [[0.5, 0.5, 0.82, 0.82, -0.35, 1], [0.5, 0.5, 0.64, 0.64, 0.6, 1]] });
            [0.86, 0.98].forEach(function (x, n) { part("disc", 0.075, 0.075, 0, x, 0.034, 1.02, n ? 0.9 : 0.5, { role: 8, under: true, lift: 3, fine: true }); });
            part("disc", 0.05, 0.05, 0, 0.74, 0.034, 1.02, 1, { role: 9, under: true, lift: 3, fine: true });
            part("panel", 0.16, 0.72, 0, 1.28, 0.034, 0.3, 0.2, { role: 8, under: true, lift: 3, radius: 0.2, fine: true, marks: [[0.5, 0.5, 0.02, 0.86, -0.9]].concat([0.12, 0.25, 0.37, 0.5, 0.63, 0.75, 0.88].map(function (y, n) { return [0.8, y, 0.04, 0.012, n === 3 ? 0.95 : 0.6]; })) });
            part("box", 0.11, 0.05, 0.06, 1.28, 0.0, 0.32, 0.95, { fine: true, tops: [[0.5, 0.5, -1, 0.16, -0.8]] });
            each(c, function (i) { things.push({ kind: "word", word: i, size: sized(c, i, R * 1.05, R * 0.22), i: i, role: 0, under: true, lift: 8 }, { kind: "word", word: i, size: sized(c, i, c.W * 0.62, c.U * 0.3), i: i, role: 1 }); });
            // The arm, from its post to the groove.
            things.push({ kind: "disc", w: R * 0.4, h: R * 0.4, ink: 0.5, role: 5, flat: true, under: true, lift: 3, marks: [[0.5, 0.5, 0.86, 0.86, -0.4, 1], [0.5, 0.5, 0.66, 0.66, 0.35, 1]] }, { kind: "box", w: R * 0.13, h: R * 0.16, d: R * 0.13, ink: 0.7, role: 5, marks: [[0.5, 0.3, -1, 0.08, -0.5], [0.5, 0.7, -1, 0.08, -0.5]] });
            [[1.03, 0.025, 0.03, 0.52, 0.85], [0.17, 0.04, 0.09, 1.12, 1], [0.03, 0.02, 0.1, 1.16, 0.9], [0.16, 0.11, 0.11, -0.16, 0.95], [0.03, 0.13, 0.13, -0.09, 0.4], [0.05, 0.05, 0.05, 1.02, 0.5]].forEach(function (one, n) { things.push({ kind: "box", w: R * one[0], h: R * one[1], d: R * one[2], x: R * one[3], z: n === 2 ? R * 0.08 : 0, ink: one[4], role: 3, fine: n > 1 && n !== 3, marks: n === 3 ? ups2(4, 0.5, 0.05, 1, -0.4, 0.15, 0.85) : undefined }); });
            things.push({ kind: "box", w: R * 0.03, h: R * 0.05, d: R * 0.03, ink: 1, role: 3, x: R * 1.15, y: R * 0.04, z: 0, fine: true });
            return { things: things, R: R };
        },
        frame: function (c, s, now, drift) {
            var go = steps(c, now, function (i) { return i; }, 0.6), R = s.R, u = share(c, now), P = 58, low = c.U * 0.12;
            var disc = chain(M(0, low, -R * 0.5), X(90));
            return {
                look: { pitch: -27 - 9 * Math.sin(u * 4), yaw: c.side * (14 - 28 * u), roll: c.side * (3 - 6 * u), y: -c.U * 0.05, zoom: 1 },
                poses: s.things.map(function (it) {
                    if (it.role === 2)
                        return { m: chain(M(0, -it.lift * 0.4, 0), disc, Z(-go * P)), a: out((now + 0.8) / 0.6) };
                    if (it.role === 7)
                        return { m: chain(M(0, -it.lift * 0.4, 0), disc), a: out((now + 0.8) / 0.6) };
                    if (it.role > 5) {
                        var place = M(it.x, low + it.y, -R * 0.5 + it.z), a_ = out((now + 0.8) / 0.6);
                        return it.role === 6 ? { m: chain(place, X(it.rx || 0), Z(it.rz || 0)), a: a_ }
                            : { m: chain(place, X(90)), a: a_, ink: it.role === 9 ? (Math.sin(drift * 4) > 0 ? 1 : 0.35) : undefined };
                    }
                    if (it.role > 2) {
                        // Lifts a hair as the record jumps to the next word.
                        var post = chain(M(R * 1.02, low - R * 0.137, -R * 1.12), Y(-128 + 5 * u + 1.2 * Math.sin(drift * 2.2)), Z(-5));
                        return { m: it.flat ? chain(M(R * 1.02, low + R * 0.034, -R * 1.12), X(90)) : it.role === 5 ? M(R * 1.02, low - R * 0.04, -R * 1.12) : chain(post, M(it.x, it.y || 0, it.z)), a: out((now + 0.7) / 0.6) };
                    }
                    var off = it.i - go, age = now - c.t[it.i] + 0.16, down = it.i + 1 < c.n ? soft((now - c.t[it.i + 1] + 0.38) / 0.2) : 0, up = age <= 0 ? 0 : spring(age, 1.5, 6) * (1 - down);
                    if (it.role === 0)
                        return Math.abs(off) > 1.9 || up > 0.5 && down === 0 ? null : { m: chain(M(0, -4, 0), disc, Z(off * -P * c.side), M(0, R * 0.7, 0)), a: 0.2 * (1 - hold(up * 2)) * hold((1.9 - Math.abs(off)) * 2) };
                    if (up <= 0.02)
                        return null;
                    var a = off * -P * c.side * Math.PI / 180;
                    return { m: chain(M(-Math.sin(a) * R * 0.7, low, -R * 0.5 + Math.cos(a) * R * 0.82), X(90 * (1 - up) + 4 * Math.sin(now * 5) * up), M(0, -it.size * 0.45 * c.rows[it.i], 0)), a: hold(up * 2) };
                })
            };
        }
    },

    // The line is a keyboard, and singing plays it.
    keys: {
        face: "plain",
        build: function (c) {
            var size = c.U * 0.15, L = c.U * 0.82, x = 0, things = [];
            each(c, function (i) {
                var w = size * c.em[i] + size * 0.8;
                things.push({ kind: "box", w: w - 3, h: size * 0.62, d: L, word: i, size: size, on: "top", ink: 0.1, edge: true, i: i, x: x + w / 2, low: L * 0.32 });
                x += w;
            });
            for (var i = 0; i + 1 < c.n; i++) {
                if (i % 7 !== 2 && i % 7 !== 6)
                    things.push({ kind: "box", w: size * 0.5, h: size * 0.44, d: L * 0.56, ink: 1, x: things[i].x + things[i].w / 2, black: true, i: i, over: 30 });
            }
            var total = x;
            things.forEach(function (it) { it.x -= total / 2; });
            return { things: things, L: L, total: total, size: size };
        },
        frame: function (c, s, now, drift) {
            var u = share(c, now), room = Math.max(0, 1 - c.W * 0.72 / s.total);
            return {
                look: { x: steps(c, now, function (i) { return s.things[i].x * Math.min(1, room * 1.35); }, 0.6), pitch: -57 + 11 * Math.sin(u * 3.4), yaw: c.side * (15 - 30 * u), roll: c.side * (-3 + 6 * u), zoom: Math.min(1.25, Math.max(1, c.W * 0.8 / s.total)), z: s.L * 0.2 },
                poses: s.things.map(function (it) {
                    var come = out((now + 1 - it.i * 0.05) / 0.6);
                    if (come <= 0)
                        return null;
                    var y = (1 - come) * c.H * 0.5;
                    if (it.black)
                        return { m: M(it.x, y - s.size * 0.6, -s.L * 0.22), a: come };
                    // Down on its beat about the far end, held as long as the word is.
                    var age = now - c.t[it.i] + 0.04, held = c.d[it.i], press = age <= 0 ? 0 : hold(age / 0.05) * (1 - out((age - held) / 0.25)) + swing(age - held, 3, 7) * -0.1;
                    return { m: chain(M(it.x, y, -s.L / 2), X(-9 * press), M(0, 0, s.L / 2)), a: come, ink: age > 0 ? 1 - 0.32 * hold((age - held) / 0.5) : undefined };
                })
            };
        }
    },

    // Chessmen on a board: each word is a piece that leaps in by a knight's move, and
    // takes a pawn where it lands.
    chess: {
        gather: 0.75,
        face: "heavy",
        build: function (c) {
            var U = c.U, q = U * 0.34, things = [], at = [];
            each(c, function (i) { at.push({ x: ((i + c.seed) % 2 ? -1.5 : 0.5) * q, z: i * q }); });
            // The board, a rank at a time; eight of them go round.
            for (var r = 0; r < 8; r++) {
                var cells = [];
                for (var k = 0; k < 4; k++)
                    cells.push([(2 * k + r % 2 + 0.5) / 8, 0.5, -0.125, 1, 0.3]);
                things.push({ kind: "box", w: q * 8, h: U * 0.09, d: q, ink: 0.26, role: 2, r: r, under: true, tops: cells, needed: true, marks: [[0.5, 0.3, -1, 0.1, 0.3]] });
            }
            each(c, function (i) {
                var size = sized(c, i, c.W * 0.46, U * 0.2), w = Math.max(U * 0.42, size * c.em[i] + U * 0.17), h = size * c.rows[i] + U * 0.13, top = -U * 0.08 - h, shade = i % 2 ? 0.88 : 1;
                function part(kind, w, h, d, ox, oy, ink, more) { things.push(Object.assign({ kind: kind, w: w, h: h, d: d, ox: ox, oy: oy, ink: ink, i: i, role: 1 }, more)); }
                part("box", w + U * 0.08, U * 0.05, U * 0.27, 0, -U * 0.025, 0.72);
                part("box", w * 0.9, U * 0.03, U * 0.2, 0, -U * 0.065, 0.5);
                part("box", w, h, U * 0.15, 0, top + h / 2, shade, { word: i, size: size, inner: true });
                // A castle, a bishop or a king.
                if ((i + c.seed) % 3 === 0)
                    [-0.4, 0, 0.4].forEach(function (x) { part("box", w * 0.2, U * 0.05, U * 0.15, x * w, top - U * 0.025, shade); });
                else if ((i + c.seed) % 3 === 1) {
                    part("box", w * 0.4, U * 0.025, U * 0.13, 0, top - U * 0.0125, 0.6);
                    part("disc", U * 0.11, U * 0.11, 0, 0, top - U * 0.07, shade, { shine: true });
                } else {
                    part("box", w * 0.4, U * 0.03, U * 0.13, 0, top - U * 0.015, 0.6);
                    part("box", U * 0.03, U * 0.12, U * 0.03, 0, top - U * 0.09, shade);
                    part("box", U * 0.09, U * 0.03, U * 0.03, 0, top - U * 0.1, shade);
                }
                if (i > 0) {
                    things.push({ kind: "box", w: U * 0.12, h: U * 0.03, d: U * 0.12, oy: -U * 0.015, ink: 0.6, i: i, role: 0, fine: true }, { kind: "box", w: U * 0.06, h: U * 0.1, d: U * 0.06, oy: -U * 0.08, ink: 0.7, i: i, role: 0, fine: true },
                        { kind: "disc", w: U * 0.085, h: U * 0.085, oy: -U * 0.155, ink: 0.85, i: i, role: 0, fine: true });
                }
            });
            return { things: things, at: at, q: q };
        },
        frame: function (c, s, now, drift) {
            var U = c.U, q = s.q, go = steps(c, now, function (i) { return i; }, 0.6), u = share(c, now), floor = U * 0.34, first = Math.floor(go) - 3, land = 0.34;
            return {
                look: { x: steps(c, now, function (i) { return s.at[i].x * 0.85; }, 0.6), y: floor - U * 0.25, z: go * q, pitch: -23 + 4 * Math.sin(u * 4), yaw: c.side * (17 - 32 * u), zoom: 1 },
                poses: s.things.map(function (it) {
                    if (it.role === 2) {
                        var rank = first + ((it.r - first) % 8 + 8) % 8;
                        return rank < -3 || rank > c.n + 1 ? null : { m: M(0, floor + U * 0.045, rank * q), a: hold((now + 1.1) * 3) * hold((rank - go + 3) * 2) };
                    }
                    var to = s.at[it.i], age = now - c.t[it.i] + land - 0.04, on = age - land;
                    if (it.role === 0) {
                        // Knocked off as the piece comes down.
                        if (it.i > go + 1.7 || on > 0.8)
                            return null;
                        var f = Math.max(0, on + 0.03), way = (it.i % 2 ? 1 : -1) * c.side;
                        return { m: chain(M(to.x + way * f * U * 2.2, floor - f * U * 1.9 + f * f * U * 4.4, to.z + f * U * 0.7), Z(way * f * 520), M(0, it.oy, 0)), a: hold((go + 1.7 - it.i) * 4) };
                    }
                    if (age <= 0 || it.i < go - 2.9)
                        return null;
                    var g = hold(age / land), way_ = to.x > 0 ? 1 : -1, x = to.x + way_ * 3 * q * (1 - g), z = to.z - q * 0.4 * (1 - g), hop = Math.sin(Math.PI * Math.min(1, 0.12 + 0.88 * g)) * U * 0.34;
                    // What is on the board already gives a start at every new one.
                    for (var k = it.i + 1; k < Math.min(c.n, it.i + 3); k++)
                        hop += Math.abs(swing(now - c.t[k] + 0.04, 3, 9)) * U * 0.05;
                    var squash = 0.1 * swing(on, 3, 9);
                    return { m: chain(M(x, floor - hop, z), Z(way_ * 9 * Math.sin(Math.PI * g)), wide(1 + squash, 1 - squash), M(it.ox, it.oy, 0)), a: hold(age * 20) * hold((it.i - go + 2.9) * 3) };
                })
            };
        }
    },

    // Let go one after another, up and away.
    balloons: {
        gather: 0.9,
        face: "serifBold",
        build: function (c) {
            var things = [];
            each(c, function (i) {
                var size = sized(c, i, c.W * 0.5, c.U * 0.22), r = c.U * (0.2 + 0.05 * rnd(i, 2));
                things.push({ kind: "panel", w: 2, h: r * 0.6, ink: 0.6, i: i, role: 1, r: r }, { kind: "disc", w: r * 1.7, h: r * 2, ink: i % 3 === 1 ? 0.16 : 0.94, edge: true, shine: true, i: i, role: 0, r: r }, { kind: "word", word: i, size: size, i: i, role: 2, r: r });
            });
            return { things: things };
        },
        frame: function (c, s, now, drift) {
            var u = share(c, now), H = c.H;
            return {
                look: { yaw: c.side * 13 * Math.sin(now * 0.7), pitch: 8 * Math.cos(now * 0.6), roll: 2 * Math.sin(now * 0.9), zoom: 0.96 - 0.06 * u },
                poses: s.things.map(function (it) {
                    var age = now - c.t[it.i] + 0.34, next = it.i + 1 < c.n ? Math.max(0, now - c.t[it.i + 1] + 0.46) : 0;
                    if (age <= 0)
                        return null;
                    // Up fast to where it is read, then on its way.
                    var y = H * 0.9 * (1 - out(age / 0.6)) - H * (1.25 * next + 0.6 * next * next) - age * H * 0.02 + H * (0.09 - 0.045 * c.rows[it.i]), side = (it.i % 2 ? 1 : -1) * c.side;
                    var x = side * c.W * (0.05 + 0.3 * soft(next * 1.6)) + Math.sin(age * 2 + it.i) * c.U * 0.03, z = -c.W * 0.32 * next * rnd(it.i, 8);
                    if (y < -H * 1.15)
                        return null;
                    var tilt = 7 * Math.sin(age * 2.6 + it.i) + 16 * swing(age, 0.8, 1.6), top = chain(M(x, y - it.r * 0.9, z), Z(tilt));
                    return it.role === 0 ? { m: chain(top, Y(20 * Math.sin(age * 1.6))) } : it.role === 1 ? { m: chain(top, M(0, it.r * 1.29, -1)) }
                        : { m: chain(top, M(0, it.r * 1.58 + it.size * 0.45 * c.rows[it.i], 1), Z(-tilt * 0.6)) };
                })
            };
        }
    }
};
