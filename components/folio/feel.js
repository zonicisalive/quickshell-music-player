.pragma library

// Words that show what they mean as they are sung: "fire" flickers and throws sparks,
// "fall" drops, "cold" shivers. To add a word, put it in one of the lists; endings
// such as -in' for -ing are seen to. Words that turn up in every other line, like
// "up" and "down", are left out on purpose.
var lists = {
    fire: "fire fires burn burns burned burning burnt flame flames blaze hell hot heat ignite inferno",
    cold: "cold colder ice icy snow snowing freeze freezing froze frozen winter chill chills shiver",
    fall: "fall falls falling fell fallen drop drops dropped dropping sink sinking collapse",
    fly: "fly flies flying flew sky skies wing wings soar soaring heaven rise rising bird birds angel angels",
    heart: "heart hearts love loved loves loving lover kiss kisses kissing heartbeat",
    crack: "break breaks breaking broke broken crack cracked shatter shattered smash smashed crash crashed crashing",
    boom: "boom bang bomb bombs explode explosion thunder lightning blast shot shots dynamite",
    sway: "dance dances dancing danced dancer spin spins spinning swing swinging twist twisted dizzy drunk",
    rain: "rain rains raining tear tears cry cries crying cried weep river rivers ocean sea wave waves water drown drowning storm flood",
    shine: "star stars starlight shine shines shining sun sunlight sunshine light lights diamond diamonds gold golden glow glowing sparkle glitter magic bright",
    ghost: "ghost ghosts gone fade fades fading faded disappear vanish vanished invisible smoke shadow shadows haunt haunted dream dreams dreaming",
    run: "run runs running ran race racing speed chase chasing rush faster hurry ride riding drive driving",
    big: "big bigger huge giant massive scream screams screaming shout louder loud",
    small: "small smaller tiny whisper whispers whispering quiet silence silent hush",
    money: "money cash dollar dollars rich coin coins millions paid",
    music: "music song songs sing sings singing melody guitar piano radio",
    jump: "jump jumps jumping jumped bounce bouncing hop",
    shake: "shake shakes shaking shook tremble trembling crazy insane mad panic scared afraid fear monster monsters demon demons"
};
var known = null;
function kindOf(text) {
    if (!known) {
        known = Object.create(null);
        Object.keys(lists).forEach(function (kind) { lists[kind].split(" ").forEach(function (word) { known[word] = kind; }); });
    }
    var plain = text.toLowerCase().replace(/['’]s$/, "").replace(/[^a-z]/g, "");
    return known[plain] || (/in$/.test(plain) ? known[plain + "g"] : undefined) || "";
}

// The same words with `feel` for those that have one. `bits` says whether little things
// fly about too: only for the first of its kind, and not again the very next line.
function felt(words, before) {
    var used = {};
    String(before || "").split(/\s+/).forEach(function (word) { used[kindOf(word)] = true; });
    return words.map(function (word) {
        var kind = kindOf(word.text);
        if (!kind)
            return word;
        var fresh = !used[kind];
        used[kind] = true;
        return Object.assign({}, word, { feel: kind, bits: fresh });
    });
}

function noise(i, salt) { var v = Math.sin(i * 127.1 + salt * 311.7) * 43758.5453; return v - Math.floor(v); }
// Comes in at once and dies away.
function ease(u) { return (1 - u) * (1 - u); }
function hump(u) { return Math.sin(Math.PI * Math.max(0, Math.min(1, u))); }

// Where a word is `u` (0..1) of the way through: x and y in type sizes, how much
// wider and taller, how far it is turned in degrees, and how much of it is seen. It
// ends as it was. Small on purpose: the word has neighbours, and is to be read.
function move(kind, u) {
    var e = ease(u), s = Math.sin;
    switch (kind) {
    case "fire": return [0.012 * s(u * 71) * e, -0.03 * hump(u), 0, 0.09 * Math.abs(s(u * 23)) * e + 0.03 * s(u * 57) * e, 0, 1 - 0.16 * Math.abs(s(u * 41)) * e];
    case "cold": return [0.035 * s(u * 120) * e, 0, -0.03 * hump(u), -0.03 * hump(u), 0.6 * s(u * 97) * e, 1];
    case "fall": {
        // Lets go, lands low, and is pulled back up.
        var down = u < 0.22 ? (u / 0.22) * (u / 0.22) : u < 0.55 ? 1 - 0.14 * hump((u - 0.22) / 0.33) : 1 - (1 - Math.pow(1 - (u - 0.55) / 0.45, 3));
        return [0, 0.26 * down, 0.05 * hump((u - 0.18) / 0.2), -0.09 * hump((u - 0.18) / 0.2), 3.4 * down, 1];
    }
    case "fly": return [0.03 * s(u * 9) * (1 - u), -0.24 * hump(Math.pow(u, 0.7)), 0, 0, -2.4 * hump(u), 1];
    case "heart": { var beat = hump((u * 2.2 % 1.1) / 0.3) * (u < 0.98 ? 1 : 0) + 0.6 * hump((u * 2.2 % 1.1 - 0.3) / 0.3); return [0, 0, 0.09 * beat * (1 - u * 0.6), 0.12 * beat * (1 - u * 0.6), 0, 1]; }
    case "crack": return [0.05 * s(u * 80) * e * e, 0.03 * e, 0.04 * e, -0.07 * e, (u < 0.75 ? -3.6 : -3.6 * (1 - (u - 0.75) / 0.25)) * Math.min(1, u * 14), 1];
    case "boom": return [0.05 * s(u * 95) * e * e, 0.05 * s(u * 83) * e * e, 0.2 * e * e, 0.28 * e * e, 1.6 * s(u * 60) * e, 1];
    case "sway": return [0.05 * s(u * 12.6) * (1 - u), -0.05 * Math.abs(s(u * 12.6)) * (1 - u), 0, 0, 6 * s(u * 12.6) * (1 - u), 1];
    case "rain": return [0, 0.05 * s(u * 14) * (1 - u), 0, 0.05 * s(u * 14 + 1) * (1 - u), 1.6 * s(u * 10) * (1 - u), 1];
    case "shine": return [0, 0, 0.06 * hump(u), 0.08 * hump(u), 0, 1];
    case "ghost": return [0.06 * s(u * 7) * (1 - u), -0.1 * hump(u), 0, 0, 0, 1 - 0.55 * hump(Math.min(1, u * 1.15))];
    case "run": return [0.12 * hump(Math.pow(u, 0.6)) - 0.05 * hump(u * 5) * (u < 0.2 ? 1 : 0), 0, 0.05 * hump(u), -0.05 * hump(u), 0, 1];
    case "big": return [0, 0, 0.2 * hump(Math.pow(u, 0.55)), 0.3 * hump(Math.pow(u, 0.55)), 0, 1];
    case "small": return [0, 0, -0.2 * hump(Math.pow(u, 0.7)), -0.2 * hump(Math.pow(u, 0.7)), 0, 1 - 0.2 * hump(u)];
    case "money": return [0, -0.07 * hump(u * 2.4) * (u < 0.42 ? 1 : 0), 0, 0, 1.6 * s(u * 20) * e, 1];
    case "music": return [0, -0.07 * Math.abs(s(u * 9.42)) * (1 - u * 0.5), 0, 0, 2.6 * s(u * 9.42) * (1 - u), 1];
    case "jump": { var h = u < 0.55 ? hump(u / 0.55) : u < 0.88 ? 0.36 * hump((u - 0.55) / 0.33) : 0, land = hump((u - 0.5) / 0.14); return [0, -0.3 * h, 0.06 * land, 0.05 * h - 0.12 * land, 0, 1]; }
    case "shake": return [0.05 * s(u * 88) * (1 - u), 0.03 * s(u * 71 + 1) * (1 - u), 0, 0, 2 * s(u * 63) * (1 - u), 1];
    }
    return [0, 0, 0, 0, 0, 1];
}
// How long it takes, in seconds.
var lasts = { fall: 1.2, boom: 0.8, crack: 1.3, jump: 0.95, run: 1, big: 1.1, ghost: 1.8, heart: 1.5, rain: 1.8, cold: 1.6 };

// The little things: what they are and how many.
var bits = {
    fire: ["spark", 9], cold: ["flake", 7], fall: ["streak", 5], fly: ["bird", 3], heart: ["heart", 5], crack: ["shard", 8], boom: ["ray", 10],
    rain: ["drop", 9], shine: ["star", 6], ghost: ["puff", 5], run: ["dash", 5], money: ["coin", 6], music: ["note", 4], sway: ["dot", 6]
};
// Where the i-th is: x in shares of the word's width from its middle, dx and y in type
// sizes, its size, turn, how much is seen, and for coins how far round it is.
function bit(kind, i, n, u, seed) {
    var a = noise(i + seed, 3), b = noise(i + seed, 7), c = noise(i + seed, 13), side = i % 2 ? 1 : -1;
    // Not all at once.
    var v = Math.max(0, Math.min(1, (u - 0.3 * b) / 0.68)), seen = v <= 0 || v >= 1 ? 0 : Math.min(1, v * 7) * Math.min(1, (1 - v) * 2.6), at = (i + 0.2 + 0.6 * a) / n - 0.5;
    switch (kind) {
    case "fire": return { x: at, dx: 0.1 * Math.sin(v * 9 + i * 2), y: 0.2 - (0.8 + 0.5 * c) * v, s: (0.1 + 0.1 * c) * (1 - 0.7 * v), r: 0, a: seen };
    case "cold": return { x: at * 1.1, dx: 0.12 * Math.sin(v * 5 + i), y: -0.75 + (1.2 + 0.3 * c) * v, s: 0.2 + 0.12 * c, r: 120 * v * side, a: 0.8 * seen };
    case "fall": return { x: at, dx: 0, y: -0.7 + 0.35 * v, s: 0.3 + 0.24 * c, r: 0, a: 0.55 * seen };
    case "fly": return { x: at * 0.7, dx: (0.7 + 0.5 * c) * v, y: -0.35 - (0.5 + 0.3 * b) * v, s: 0.26 + 0.1 * c, r: -8, a: seen, turn: Math.sin(v * 26 + i) };
    case "heart": return { x: at, dx: 0.08 * Math.sin(v * 7 + i), y: -0.1 - (0.65 + 0.35 * c) * v, s: (0.15 + 0.12 * c) * Math.min(1, v * 5), r: 14 * Math.sin(v * 6 + i), a: seen };
    case "crack": { var w = 1 - Math.pow(1 - u, 2); return { x: at * (1 + 0.25 * w), dx: 0, y: side * (0.44 + 0.28 * w) + 0.7 * u * u, s: 0.14 + 0.16 * c, r: 45 + 260 * u * (a - 0.5), a: Math.min(1, u * 9) * Math.min(1, (1 - u) * 2.4) }; }
    case "boom": { var t = i / n * Math.PI * 2, o = 1 - Math.pow(1 - Math.min(1, u * 1.15), 2); return { x: Math.cos(t) * (0.5 + 0.12 * o), dx: Math.cos(t) * 0.35 * o, y: Math.sin(t) * (0.5 + 0.35 * o), s: 0.4 * (1 - o) + 0.08, r: t * 57.3, a: Math.min(1, u * 12) * (1 - o) }; }
    case "rain": return { x: at * 1.05, dx: -0.05 * v, y: -0.7 + 1.35 * v * v + 0.15 * v, s: 0.17 + 0.1 * c, r: 4, a: 0.85 * seen };
    case "shine": { var z = Math.max(0, Math.min(1, (u - 0.11 * i) / 0.42)); return { x: side * (0.5 - 0.42 * a), dx: side * 0.08, y: (i % 3 - 1) * 0.42 + 0.14 * (b - 0.5), s: (0.42 + 0.26 * c) * hump(z), r: 40 * z, a: hump(z) }; }
    case "ghost": return { x: at, dx: 0.2 * v * side, y: 0.1 - 0.6 * v, s: (0.24 + 0.2 * c) * (0.5 + v), r: 0, a: 0.2 * seen };
    case "run": return { x: -0.5, dx: -0.05 - (0.45 + 0.3 * c) * v, y: (i / (n - 1) - 0.5) * 0.7, s: (0.3 + 0.25 * a) * (1 - 0.5 * v), r: 0, a: 0.8 * seen };
    case "money": return { x: at, dx: 0.1 * side * v, y: -0.1 - 2.2 * v * (1 - v) * (0.75 + 0.4 * c) + 0.55 * v * v, s: 0.24 + 0.08 * c, r: 0, a: seen, turn: Math.cos(v * 14 + i) };
    case "music": return { x: at, dx: 0.12 * Math.sin(v * 8 + i), y: -0.2 - 0.7 * v, s: 0.26 + 0.08 * c, r: 12 * Math.sin(v * 7 + i * 2), a: seen };
    case "sway": { var q = u * 5 + i / n * Math.PI * 2; return { x: Math.cos(q) * 0.5, dx: Math.cos(q) * 0.2, y: Math.sin(q) * 0.52, s: 0.1 + 0.05 * c, r: 0, a: Math.min(1, u * 6) * Math.min(1, (1 - u) * 3) * (0.45 + 0.4 * Math.sin(q)) }; }
    }
    return { x: 0, dx: 0, y: 0, s: 0, r: 0, a: 0 };
}
