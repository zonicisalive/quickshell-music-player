.pragma library
.import "folio.js" as Folio

// From one 3D scene to the next. The two stand in one space, the next one round
// a corner, a floor down, over an edge or far behind, and one camera goes from
// the first to the second. FolioCross runs it.
//
// The page is W by H and seen from D in front of it. A way gives, for how far the
// camera has got (0..1), where each scene is from where it stands now, as matrices
// `old` and `next`; and `line`, two points of the crease between them, with `to`,
// which way from it the next one is, or `gate`, if that is seen through an opening
// instead.

var M = Folio.moved, X = Folio.turnedX, Y = Folio.turnedY, Z = Folio.turnedZ;
function chain() { return Folio.chain(Array.prototype.slice.call(arguments)); }
function hold(u) { return u < 0 ? 0 : u > 1 ? 1 : u; }
function soft(u) { u = hold(u); return u * u * (3 - 2 * u); }
function into(u) { u = hold(u); return u * u; }
function out(u) { u = 1 - hold(u); return 1 - u * u * u; }

// Two walls that meet, `far` in front of the point the camera turns about; less
// than nothing, and they are two sides of a block that turns.
function walls(turn, along, far, angle, side) {
    return function (e, c) {
        var way = (far > 0 ? 1 : -1) * side, p = far * c.D;
        function about(a) { return chain(M(0, 0, p), turn(a), M(0, 0, -p)); }
        var crease = chain(M(0, 0, p), turn(way * angle * (e - 0.5)), M(0, 0, -p / Math.cos(angle * Math.PI / 360)));
        // The camera leans into it.
        var lean = Z(c.lean * 7 * Math.sin(Math.PI * e) * side);
        return {
            old: chain(lean, about(way * angle * e)), next: chain(lean, about(way * angle * (e - 1))),
            line: [Folio.carried(chain(lean, crease), along[0] * -c.W, along[1] * -c.W, 0), Folio.carried(chain(lean, crease), along[0] * c.W, along[1] * c.W, 0)],
            to: [along[1] * side, along[0] * side]
        };
    };
}
// Rounding x turns the other way about than rounding y.
function tip(a) { return X(-a); }

var ways = {
    // Round the corner of a room, or up or down to its ceiling or floor.
    corner: function (side) { return walls(Y, [0, 1], 0.78, 76, side); },
    // The same with less of a turn, for a sheet, whose far edge would come too near.
    bend: function (side) { return walls(Y, [0, 1], 1, 55, side); },
    floor: function (side) { return walls(tip, [1, 0], 0.78, 58, side); },
    // A block turning, to its next side or tipping over.
    block: function (side) { return walls(Y, [0, 1], -0.66, 80, side); },
    over: function (side) { return walls(tip, [1, 0], -0.48, 78, side); },
    // Back until both are in sight, along, and in again.
    leap: function (side) {
        return function (e, c) {
            var far = c.W * 1.3, back = Math.sin(Math.PI * e), view = chain(Z(c.lean * 5 * back * side), M(0, 0, -0.62 * c.D * back), Y(-13 * back * side));
            var old = chain(view, M(-far * e * side, 0, 0));
            return { old: old, next: chain(view, M(far * (1 - e) * side, 0, 0)), line: [Folio.carried(old, far / 2 * side, -c.W, 0), Folio.carried(old, far / 2 * side, c.W, 0)], to: [side, 0] };
        };
    },
    // Forward through the old scene to the one far behind it.
    dive: function (side) {
        return function (e, c) {
            var x = c.W * 0.5 * side, z = -1.7 * c.D, turn = -24 * side, bank = soft(e);
            var back = chain(Z(-c.lean * 9 * Math.sin(Math.PI * e) * side), Y(-turn * bank), M(-x * bank, 0, -z * e));
            return { old: back, next: chain(back, M(x, 0, z), Y(turn)), gate: true, through: true };
        };
    },
    // Backward, out of the old scene, till the next one comes past the camera.
    pull: function (side) {
        return function (e, c) {
            var x = c.W * 0.4 * side, z = 1.25 * c.D, turn = 20 * side, bank = soft(e);
            var back = chain(Z(c.lean * 6 * Math.sin(Math.PI * e) * side), Y(-turn * bank), M(-x * bank, 0, -z * e));
            return { old: back, next: chain(back, M(x, 0, z), Y(turn)), away: true };
        };
    }
};

// How each scene likes to be left: the way, and the side it has to be, if any.
// A side of 1 is to the right, or down.
var likes = {
    train: [["leap", 1], ["corner", 1]], bridge: [["dive"], ["floor", 1]], hoist: [["floor", 1], ["leap"]], lift: [["floor", 1], ["over", 1]],
    factory: [["leap", 1], ["corner", 1]], slots: [["over"], ["block"]], wheel: [["corner"], ["floor", 1]], drawers: [["block"], ["over"]],
    gates: [["dive"]], city: [["floor", -1], ["leap"]], balance: [["block"], ["floor", -1]], orbit: [["dive"], ["pull"]],
    strike: [["dive"], ["corner"]], leporello: [["corner", 1], ["block", 1]], turnstile: [["corner"], ["block"]], gondola: [["corner"], ["floor", 1]],
    popup: [["floor", -1], ["over", -1]], highway: [["dive"], ["corner"]], record: [["floor"], ["corner"]], keys: [["over", -1], ["leap"]],
    chess: [["block"], ["dive"]], balloons: [["floor", -1], ["over", -1]],
    carousel: [["corner"]], panorama: [["corner"]], treads: [["floor", -1]], helix: [["floor", 1], ["pull"]], cube: [["block"]], prism: [["over"]],
    deck: [["leap"], ["over"]], gallery: [["leap", 1], ["corner", 1]], globe: [["pull"], ["block"]], whirl: [["dive"]], summit: [["floor", -1], ["leap"]],
    accordion: [["corner"], ["leap"]], ladder: [["floor", 1], ["over", 1]], doors: [["dive"], ["corner"]], swarm: [["dive"], ["pull"]],
    regatta: [["leap"], ["corner"]], swings: [["corner"], ["leap", 1]], typewriter: [["floor", -1], ["over"]], film: [["floor", 1], ["over", 1]], theatre: [["dive"], ["corner"]],
    escalator: [["floor", 1], ["corner"]], banner: [["leap", 1], ["pull"]], toaster: [["floor", -1], ["block"]], shelf: [["leap", 1], ["corner", 1]], laundry: [["leap", 1], ["corner"]],
    jackbox: [["floor", -1], ["leap", 1]], totem: [["block"], ["floor", 1]], windmill: [["corner"], ["pull"]], flipchart: [["over", -1], ["block"]], signpost: [["corner"], ["floor", 1]],
    pillars: [["leap", 1], ["floor", 1]], nest: [["dive"], ["pull"]], parachute: [["floor", 1], ["dive"]], ruler: [["leap", 1], ["block"]], trapdoor: [["floor", 1], ["over", 1]],
    coaster: [["leap", 1], ["corner", 1]], fan: [["block"], ["pull"]], pulley: [["floor", 1], ["corner"]], pistons: [["over"], ["leap", 1]],
    slam: [["pull"], ["over"]], cards: [["over"], ["leap"]]
};
var all = ["corner", "floor", "block", "over", "leap", "dive"];

// { name, side } for leaving `from`; not `last`'s way again. `flips` if the page
// changes tone with it, `fast` if there is no time for a long way, `sheet` if one of
// the two is flat.
function pick(from, line, last, flips, fast, sheet) {
    var own = (likes[from] || []).concat(all.filter(function (_, i) { return Folio.noise(line + 5, 60 + i) < 0.4; }).map(function (name) { return [name]; }));
    var fit = own.filter(function (way) { return way[0] !== (last === "bend" ? "corner" : last) && !(flips && way[0] === "pull") && !(fast && ["dive", "pull", "leap"].indexOf(way[0]) >= 0); });
    if (fit.length === 0)
        fit = [[fast ? (last === "block" ? "over" : "block") : last === "corner" || last === "bend" ? "block" : "corner"]];
    // Its own way mostly.
    var way = fit[Folio.noise(line + 5, 58) < 0.75 ? 0 : Math.floor(Folio.noise(line + 5, 59) * fit.length)];
    return { name: sheet && way[0] === "corner" ? "bend" : way[0], side: way[1] || (Folio.noise(line + 5, 57) < 0.5 ? -1 : 1) };
}

// What a play in stage.js or plays.js does as it is left, with k 0..1 of the time gone: `w`
// moves a thing about in the room, `l` in its own place, `a` fades it. Those that
// aren't here only stay behind.
var parts = {
    // The road falls away.
    bridge: function (it, i, k, c) { return { w: M(0, into(k * 1.5 - 0.12 * ((it.i !== undefined ? it.i : it.k !== undefined ? it.k : i) % 4)) * c.H * 1.3, 0) }; },
    // The crane takes the lot up with it.
    hoist: function (it, i, k, c) { return { w: chain(M(0, -into(k * 1.1) * c.H * 1.5, 0), Z(5 * Math.sin(k * 9) * k)) }; },
    lift: function (it, i, k, c) { return { w: M(0, -into(k * 1.1) * c.H * 1.5, 0) }; },
    // The belt runs on.
    factory: function (it, i, k, c) { return it.role === 0 ? { w: M(-into(k * 1.2) * c.W * 1.7, 0, 0) } : null; },
    slots: function (it, i, k, c) { return { l: X(-into(k * 1.2) * 540 * (1 + 0.3 * (it.i % 3))), w: M(0, 0, -into(k) * c.U * 0.5 * (it.i % 3)) }; },
    wheel: function (it, i, k, c, s) { var y = -s.R - s.h * 0.9; return { w: chain(M(0, y, 0), Z(into(k) * 85 * c.side), M(0, -y, 0)) }; },
    // All of them out, one after another.
    drawers: function (it, i, k, c) { return { l: M(0, 0, soft(k * 1.5 - 0.5 * Folio.noise(it.i, 71)) * c.U * 0.7) }; },
    gates: function (it, i, k, c) { return it.frame ? null : { l: chain(M(it.side * it.full / 4, 0, 0), Y(it.side * 112 * out(k * 1.9)), M(-it.side * it.full / 4, 0, 0)) }; },
    city: function (it, i, k, c) { return { w: M(0, into(k * 1.25 - 0.3 * Folio.noise(i >> 1, 72)) * c.U * 1.9, 0) }; },
    // It tips right over and what is on it slides off.
    balance: function (it, i, k, c, s) {
        var b = s.h * 1.5;
        return it.role === 2 ? null : { w: chain(M(0, b, 0), Z(into(k) * 65 * c.side), M(0, -b, 0)), l: it.role === 0 ? M(into(k * 1.2) * c.W * 0.7 * c.side, 0, 0) : null };
    },
    orbit: function (it, i, k, c) { return it.k === undefined ? { w: M(0, 0, 0) } : { w: Folio.scaled(1 + 1.6 * into(k)) }; },
    turnstile: function (it, i, k, c, s) { var x = -s.w / 2 * c.side; return { w: chain(M(x, 0, 0), Y(-105 * out(k * 1.2) * c.side), M(-x, 0, 0)) }; },
    gondola: function (it, i, k, c) { var far = into(k) * c.W * 1.1, a = 13 * Math.PI / 180, b = 52 * Math.PI / 180; return it.role === 2 ? null : { w: M(far * c.side * Math.cos(b) * Math.cos(a), far * Math.cos(b) * Math.sin(a), far * Math.sin(b)) }; },
    // The words lie down again.
    popup: function (it, i, k, c) {
        if (it.role === 2)
            return null;
        if (it.role === 1)
            return { a: 1 - hold(k * 3) };
        var foot = it.role === 3 ? it.up / 2 : it.up + it.h / 2;
        return { l: chain(M(0, foot, 0), X(96 * into(k * 2.2 - 0.12 * (it.i % 5))), M(0, -foot, 0)) };
    },
    highway: function (it, i, k, c) { return it.role < 2 ? { w: M(0, 0, into(k) * c.W * 1.2) } : null; },
    record: function (it, i, k, c) { return { w: chain(M(into(k) * c.W * 1.1 * c.side, 0, 0), Z(into(k) * 14 * c.side)) }; },
    // A glissando.
    keys: function (it, i, k, c) { return { w: M(0, into(k * 1.7 - 0.07 * Math.min(10, it.i)) * c.H * 1.3, 0) }; },
    chess: function (it, i, k, c) { return it.role === 1 ? { l: chain(M(-it.ox, -it.oy, 0), Z(into(k * 1.5 - 0.1 * (it.i % 3)) * 88 * c.side), M(it.ox, it.oy, 0)) } : null; },
    // Off with the wind, down through the floor, up into the flies.
    regatta: function (it, i, k, c) { return it.role === 0 ? { w: M(into(k) * c.W * 1.3 * c.side, 0, 0) } : null; },
    trapdoor: function (it, i, k, c) { return it.role === 0 ? { w: M(0, into(k * 1.3) * c.H * 1.6, 0) } : null; },
    theatre: function (it, i, k, c) { return it.role < 2 ? { w: M(0, -into(k * 1.3) * c.H * 1.2, 0) } : null; },
    parachute: function (it, i, k, c) { return { w: M(0, into(k * 1.1) * c.H * 1.6, 0) }; },
    toaster: function (it, i, k, c) { return it.role === 0 ? { w: M(0, -into(k * 1.4) * c.H * 1.4, 0) } : null; },
    laundry: function (it, i, k, c) { return { w: M(-into(k) * c.W * 1.1 * c.side, 0, 0) }; },
    balloons: function (it, i, k, c) { return { w: M(0, -into(k * 1.2) * c.H * 1.7 * (1 + 0.3 * (it.i % 2)), 0) }; }
};
