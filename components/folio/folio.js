.pragma library

.import "kit.js" as Kit

// What has been found out since the shell began, for every page.
var found = { slow: false };

// Folio's brains, kept free of QML so they can be tested on their own: reading
// a song's structure out of its timed lyrics, and fitting words into a box.

// What counts as fast: a section whose fastest line has five words a second, as
// section.rush has it. From there on only steady scenes, and no show between lines.
var FAST = 4.25;
function isFast(id) {
    return scenes.some(function (scene) { return scene.id === id && scene.least > 0; });
}

// Which of the shared engines plays a scene, "" for one with a file of its own.
function engineOf(id) {
    return Kit.engines[id] || "";
}

// Every scene, calmest first. `pace` is which third of the song it suits:
// 0 the slowest sung sections, 2 the fastest. `most` is how many words a second
// it can take, whatever the rest of the song is like. A scene without `most` has
// the whole line there early and holds it still. `least` is for one made for fast lines: it doesn't come up
// below that, and above it comes up first, `often` twice as much as the rest.
// `holds` is how many seconds every line has to last, for one that takes a while
// to come and go.
var scenes = [
    { id: "blade",    label: "Blade",     pace: [0], most: 3 },
    { id: "ring",     label: "Ring",      pace: [0], most: 3 },
    { id: "mobile",   label: "Mobile",    pace: [0], most: 3 },
    { id: "fold",     label: "Fold",      pace: [0, 1], most: 3 },
    { id: "thread",   label: "Thread",    pace: [0, 1], most: 3 },
    { id: "drift",    label: "Drift",     pace: [0, 1], most: 3 },
    { id: "depth",    label: "Depth",     pace: [0, 1], most: 3.2 },
    { id: "label",    label: "Label",     pace: [1], most: 3.2 },
    { id: "dial",     label: "Dial",      pace: [1], most: 2.6 },
    { id: "steps",    label: "Steps",     pace: [1], most: 2.6 },
    { id: "shards",   label: "Shards",    pace: [1, 2], most: 3 },
    { id: "turn",     label: "Page turn", pace: [1, 2], most: 4.25 },
    { id: "horizon",  label: "Horizon",   pace: [0, 1], most: 2.6 },
    { id: "spiral",   label: "Spiral",    pace: [0, 1], most: 2.6 },
    { id: "block",    label: "Block",     pace: [1] },
    { id: "flight",   label: "Flight",    pace: [1, 2], most: 2.4 },
    { id: "solid",    label: "Solid",     pace: [2], most: 3.2 },
    { id: "slices",   label: "Slices",    pace: [2], most: 4.25 },
    { id: "headline", label: "Headline",  pace: [2], most: 4.25 },
    { id: "stamp",    label: "Stamp",     pace: [2], most: 4.25 },
    { id: "chant",    label: "Chant",     pace: [2] },
    { id: "tower",    label: "Tower",     pace: [1, 2], most: 2.8 },
    { id: "facets",   label: "Facets",    pace: [0, 1, 2], most: 3 },
    { id: "score",    label: "Score",     pace: [0, 1], most: 2.4 },
    { id: "stretch",  label: "Stretch",   pace: [1, 2], most: 4.25 },
    { id: "board",    label: "Board",     pace: [0, 1], most: 3 },
    { id: "ribbon",   label: "Ribbon",    pace: [0, 1], most: 2, holds: 2.2 },
    { id: "toss",     label: "Toss",      pace: [1, 2], most: 3 },
    { id: "drum",     label: "Drum",      pace: [1, 2], least: 2.6, often: true },
    { id: "marker",   label: "Marker",    pace: [1, 2], least: 2.6 },
    { id: "press",    label: "Press",     pace: [2], least: 2.6 },
    { id: "bricks",   label: "Bricks",    pace: [1, 2], least: 2.6 },
    { id: "rush",     label: "Rush",      pace: [2], least: 2.6 },
    { id: "poster",   label: "Poster",    pace: [1, 2], least: 2.6, often: true },
    { id: "cuts",     label: "Cuts",      pace: [2], least: 2.6, most: 4.25, often: true }
].concat(Kit.scenes);

// A number of its own for a name.
function mark(id) {
    var sum = 0;
    for (var i = 0; i < id.length; i++)
        sum = (sum * 31 + id.charCodeAt(i)) % 4093;
    return sum;
}

var CJK = /[\u3040-\u30ff\u3400-\u9fff\uf900-\ufaff]/;

function normalize(text) {
    return (text || "").toLowerCase().replace(/[.,!?;:'"“”‘’()\[\]\-]+/g, " ").replace(/\s+/g, " ").trim();
}

// Repeatable 0..1 for a pair of numbers, so a replayed line looks the same.
function noise(a, b) {
    var v = Math.sin((a + 1) * 127.1 + (b + 1) * 311.7) * 43758.5453;
    return v - Math.floor(v);
}

// Languages written without spaces arrive as one long word; break those into
// short runs so they can wrap and land in turn like any other line.
function breakLongRuns(words) {
    var out = [];
    for (var i = 0; i < words.length; i++) {
        var word = words[i];
        var chars = Array.from(word.text);
        if (chars.length <= 5 || !CJK.test(word.text)) {
            out.push(word);
            continue;
        }
        var parts = Math.ceil(chars.length / 4);
        for (var part = 0; part < parts; part++) {
            // Even shares, so no run is left with a single character.
            var at = Math.round(chars.length * part / parts);
            var run = chars.slice(at, Math.round(chars.length * (part + 1) / parts));
            out.push({
                t: word.t + word.d * at / chars.length,
                d: word.d * run.length / chars.length,
                text: run.join("")
            });
        }
    }
    return out;
}

var FILLER = /^(through|though|because|cause|every|about|would|could|should|there|there's|where|their|these|those|which|while|with|without|within|that|that's|this|then|than|when|what|your|you're|from|have|having|been|being|were|will|into|onto|just|before|after|until|under|over|around|between|against|gonna|wanna|gotta|don't|won't|can't|couldn't|wouldn't|didn't|ain't)$/i;

// How each word is sung, for a line's words from the lyrics or, when those only
// time whole lines (`exact` false), from what the text gives away. Adds
//   hold   0..1, held on to for much longer than it takes to say
//   shout  0..1, soft  0..1
//   wide   how far it may stretch while it is held; layouts keep room for it
//   key    this is the word the line turns on, if `keyed`
function perform(words, exact, keyed) {
    var n = words.length;
    var whole = words.map(function (word) { return word.text; }).join(" ");
    // A line all in capitals is only written that way.
    var loud = whole !== whole.toUpperCase();
    var aside = false, slow = 0;
    for (var i = 0; i < n; i++)
        slow += words[i].d / n;
    var out = words.map(function (word, i) {
        var text = word.text, length = Array.from(text).length;
        var spoken = 0.24 + 0.055 * length;
        var hold = exact ? (word.d - Math.max(0.75, spoken * 1.8)) / 1.2 : i === n - 1 && slow > 0.55 ? 0.4 : 0;
        // "Ohhh", "heeey".
        if (/([^\s.\-_!?])\1\1/.test(text))
            hold = Math.max(hold, 0.75);
        hold = Math.max(0, Math.min(1, hold));
        var shout = /!/.test(text) || (loud && length > 2 && text !== text.toLowerCase() && text === text.toUpperCase()) ? 0.8 : 0;
        // Backing vocals are written in brackets.
        if (/[(\uff08]/.test(text))
            aside = true;
        var soft = aside ? 1 : 0;
        if (/[)\uff09]/.test(text))
            aside = false;
        return { t: word.t, d: word.d, text: text, hold: hold, shout: shout, soft: soft, wide: 1 + 0.4 * hold, key: false };
    });
    if (keyed && n > 1) {
        var best = -1, most = 0;
        for (i = 0; i < n; i++) {
            var size = Array.from(words[i].text.replace(/[^\p{L}\p{M}\p{N}]/gu, "")).length;
            // Long words that carry little.
            if (FILLER.test(words[i].text.replace(/[^\p{L}']/gu, "")))
                size = Math.min(size, 2);
            var score = size * (CJK.test(words[i].text) ? 2 : 1) + Math.min(2, words[i].d) * 2 + i * 0.05;
            if (size > 1 && score > most) {
                most = score;
                best = i;
            }
        }
        if (best >= 0)
            out[best].key = true;
    }
    return out;
}

// Whether a line reads right to left (Hebrew, Arabic and their relatives).
function isRtl(words) {
    return words.length > 0 && /[\u0590-\u08ff\ufb1d-\ufdff\ufe70-\ufeff]/.test(words[0].text);
}

function wordCount(text) {
    if (CJK.test(text))
        return Math.max(1, Array.from(text).length / 2);
    return text.split(/\s+/).filter(function (p) { return p.length > 0; }).length;
}

// Splits the song into sections and gives each a scene and a page tone.
// Returns one { section, scene, dark } per line.
//   - a section ends at a pause, where a repeated passage (a chorus) starts or
//     stops, or after `limit` lines
//   - its scene follows how fast it is sung compared with the rest of the song
//   - a chorus turns the page dark, and comes back in the scene it first had
function analyse(lines, off, limit) {
    limit = limit > 0 ? limit : 3;
    var i, s;
    var n = lines.length;
    var keys = [], seen = {}, repeated = [];
    for (i = 0; i < n; i++) {
        var key = normalize(lines[i].text);
        keys.push(key);
        if (key)
            seen[key] = (seen[key] || 0) + 1;
    }
    // An empty line takes the state of the line before it.
    for (i = 0; i < n; i++)
        repeated.push(keys[i] ? seen[keys[i]] > 1 : (i > 0 && repeated[i - 1]));

    var sections = [];
    for (i = 0; i < n; i++) {
        var current = sections[sections.length - 1];
        var length = current ? i - current.first : 0;
        var paused = i > 0 && lines[i].time - lines[i - 1].time >= 7;
        // One stray repeated line isn't a chorus; the change has to hold.
        var turned = i > 0 && repeated[i] !== repeated[i - 1]
            && (i + 1 >= n || repeated[i + 1] === repeated[i]);
        if (!current || paused || turned || length >= limit)
            sections.push({ first: i, last: i });
        else
            current.last = i;
    }

    var darkLines = 0;
    for (s = 0; s < sections.length; s++) {
        var section = sections[s];
        var words = 0, time = 0, repeats = 0, fastest = 0, briefest = 60;
        section.key = "";
        for (i = section.first; i <= section.last; i++) {
            if (!keys[i])
                continue;
            section.key = section.key || keys[i];
            words += wordCount(lines[i].text);
            // One line that rushes counts too, but not a shout or two.
            var lasts = i + 1 < n ? lines[i + 1].time - lines[i].time : 4;
            briefest = Math.min(briefest, lasts);
            if (lasts > 0.6 && wordCount(lines[i].text) > 3)
                fastest = Math.max(fastest, wordCount(lines[i].text) / lasts);
            time += i + 1 < n ? Math.max(0.5, Math.min(6, lines[i + 1].time - lines[i].time)) : 4;
            repeats += repeated[i] ? 1 : 0;
        }
        var count = section.last - section.first + 1;
        section.pace = time > 0 ? words / time : 0;
        section.rush = Math.max(section.pace, fastest * 0.85);
        section.briefest = briefest;
        section.dark = repeats * 2 > count;
        if (section.dark)
            darkLines += count;
    }
    // A song that is nearly all refrain would sit on the dark page; alternate.
    if (darkLines > n * 0.6) {
        for (s = 0; s < sections.length; s++)
            sections[s].dark = s % 2 === 1;
    }

    var ranked = sections.slice().sort(function (a, b) { return a.pace - b.pace || a.first - b.first; });
    for (s = 0; s < ranked.length; s++)
        ranked[s].tier = ranked.length < 3 ? 1 : Math.min(2, Math.floor(s * 3 / ranked.length));

    var on = scenes.filter(function (scene) { return (off || []).indexOf(scene.id) < 0; });
    if (on.length === 0)
        on = scenes;
    var uses = {};
    // Ties are settled by the song itself, so each one opens differently.
    var song = 0;
    for (i = 0; i < Math.min(n, 4); i++) {
        for (s = 0; s < keys[i].length; s++)
            song = (song * 31 + keys[i].charCodeAt(s)) % 9973;
    }
    function rank(scene) {
        var id = scene.id;
        return (uses[id] || 0) * (scene.often ? 0.6 : 1) + noise(song, mark(id)) * 0.9 - (scene.least ? 0.5 : 0);
    }
    var chosen = {}, previous = "", out = [];
    for (s = 0; s < sections.length; s++) {
        var sec = sections[s];
        var readable = on.filter(function (scene) { return !(sec.rush > scene.most) && !(sec.rush < scene.least)
            && !(sec.briefest < scene.holds); });
        var pick = sec.dark ? chosen[sec.key] : undefined;
        // The refrain again, only faster this time.
        if (pick && readable.length > 0 && !readable.some(function (scene) { return scene.id === pick; }))
            pick = undefined;
        if (!pick) {
            var pool = readable.filter(function (scene) { return scene.pace.indexOf(sec.tier) >= 0 || scene.least > 0; });
            // Nothing left on for this pace, or only what just played: widen.
            if (pool.length === 0 || (pool.length === 1 && pool[0].id === previous))
                pool = readable.length > 0 ? readable : on;
            var best = null;
            for (i = 0; i < pool.length; i++) {
                if (pool[i].id === previous && pool.length > 1)
                    continue;
                if (!best || rank(pool[i]) < rank(best))
                    best = pool[i];
            }
            pick = best.id;
            if (sec.dark && sec.key)
                chosen[sec.key] = pick;
        }
        uses[pick] = (uses[pick] || 0) + 1;
        previous = pick;
        for (i = sec.first; i <= sec.last; i++)
            out.push({ section: s, scene: pick, dark: sec.dark, rush: sec.rush });
    }
    return out;
}

// The letters of a word, accents kept with their letters. A word in a script
// that joins or stacks its letters stays in one piece.
function letters(text) {
    if (/[\u0590-\u109f\u1780-\u17ff]/.test(text))
        return [text];
    var out = [];
    Array.from(text.normalize("NFC")).forEach(function (part) {
        if (out.length > 0 && /[\u0300-\u036f\u3099\u309a\ufe0e\ufe0f\u200d]/.test(part))
            out[out.length - 1] += part;
        else
            out.push(part);
    });
    return out;
}

// Splits `widths` into exactly `count` rows with the widest row as narrow as
// possible. Returns [[firstIndex, lastIndex], ...].
function balance(widths, gap, count) {
    var n = widths.length;
    var sum = [0];
    for (var i = 0; i < n; i++)
        sum.push(sum[i] + widths[i]);
    function span(a, b) { return sum[b + 1] - sum[a] + gap * (b - a); }
    var cost = [], cut = [];
    for (var r = 0; r < count; r++) {
        cost.push([]);
        cut.push([]);
        for (var end = r; end < n; end++) {
            if (r === 0) {
                cost[0][end] = span(0, end);
                cut[0][end] = 0;
                continue;
            }
            cost[r][end] = Infinity;
            for (var start = r; start <= end; start++) {
                var c = Math.max(cost[r - 1][start - 1], span(start, end));
                if (c < cost[r][end]) {
                    cost[r][end] = c;
                    cut[r][end] = start;
                }
            }
        }
    }
    var rows = [], last = n - 1;
    for (r = count - 1; r >= 0; r--) {
        var from = cut[r][last];
        rows.unshift([from, last]);
        last = from - 1;
    }
    return rows;
}

// Lays words out as big as they go in a box. Widths come in ems, so one
// measurement serves every size.
//   lead     row height in ems
//   weights  optional size of each word relative to the row, so a headline can
//            set its strong words large and the rest small
//   maxSize  ceiling for the type size
//   rtl      set the words from right to left
// Returns the block's { width, height, size, words: [{ x, y, w, h, size, row }] }.
function fit(widths, boxW, boxH, options) {
    var gap = options.gap, lead = options.lead, weights = options.weights;
    var n = widths.length;
    if (n === 0 || boxW <= 0 || boxH <= 0)
        return { width: 0, height: 0, size: 0, words: [] };
    function weight(i) { return weights ? weights[i] : 1; }
    var ems = widths.map(function (w, i) { return Math.max(0.1, w) * weight(i); });
    var best = null;
    for (var count = 1; count <= Math.min(n, 9); count++) {
        var parts = balance(ems, gap, count);
        var spans = [], heights = [], total = 0;
        for (var r = 0; r < count; r++) {
            var span = gap * (parts[r][1] - parts[r][0]), tallest = 0;
            for (var i = parts[r][0]; i <= parts[r][1]; i++) {
                span += ems[i];
                tallest = Math.max(tallest, weight(i));
            }
            spans.push(span);
            heights.push(tallest * lead);
            total += tallest * lead;
        }
        var size = Math.min(options.maxSize || Infinity, boxW / Math.max.apply(null, spans), boxH / total);
        if (!best || size > best.size * 1.001)
            best = { size: size, parts: parts, spans: spans, heights: heights, total: total };
    }
    var words = [], y = 0, width = Math.max.apply(null, best.spans) * best.size;
    for (r = 0; r < best.parts.length; r++) {
        var x = options.center ? (width - best.spans[r] * best.size) / 2 : 0;
        for (i = best.parts[r][0]; i <= best.parts[r][1]; i++) {
            var own = best.size * weight(i);
            // Mixed sizes share a baseline, which sits about a fifth of the
            // way up each word's own row height.
            var h = own * lead;
            words.push({
                x: options.rtl ? width - x - ems[i] * best.size : x, y: y + (best.heights[r] * best.size - h) * 0.8,
                w: ems[i] * best.size, h: h, size: own, row: r
            });
            x += (ems[i] + gap) * best.size;
        }
        y += best.heights[r] * best.size;
    }
    return { width: width, height: y, size: best.size, words: words };
}

// How much a w x h block must shrink to sit inside a box once tilted.
function tiltScale(w, h, degrees, boxW, boxH) {
    var a = Math.abs(degrees) * Math.PI / 180;
    var c = Math.cos(a), s = Math.sin(a);
    return Math.min(1, boxW / (w * c + h * s), boxH / (w * s + h * c));
}

// Relative sizes for a headline: the words held longest are set large.
function emphasis(words) {
    if (words.length < 3)
        return words.map(function () { return 1; });
    var ranked = words.map(function (word, i) {
        return { i: i, score: word.d + Array.from(word.text).length * 0.05 };
    }).sort(function (a, b) { return b.score - a.score || a.i - b.i; });
    var out = words.map(function () { return 0.56; });
    for (var k = 0; k < Math.ceil(words.length * 0.45); k++)
        out[ranked[k].i] = 1;
    return out;
}

// A scene for a passage that turned out calmer (tier 0) or bigger (2) than its
// words suggest: one that suits, other than `not`, and can be read at `rush` words
// a second; repeatable for a seed.
function pick(tier, off, not, seed, rush) {
    var pool = scenes.filter(function (scene) {
        return (scene.pace.indexOf(tier) >= 0 || scene.least > 0) && !(rush > scene.most) && !(rush < scene.least) && !scene.holds && scene.id !== not && (off || []).indexOf(scene.id) < 0;
    });
    return pool.length > 0 ? pool[Math.floor(noise(seed, 16) * pool.length)].id : "";
}
// Whether a scene is made for that tier.
function suits(id, tier) {
    return scenes.some(function (scene) { return scene.id === id && scene.pace.indexOf(tier) >= 0; });
}

// Scatters n words loosely over a page, keeping clear of `keep` (a rect) and
// of each other: each takes the roomiest of a handful of random spots. A new
// seed gives a new arrangement. Returns [{ x, y, scale, tilt }].
function scatter(n, width, height, keep, seed, sizes) {
    var out = [];
    for (var i = 0; i < n; i++) {
        var scale = 0.75 + 1.15 * Math.pow(noise(seed, i * 5 + 1), 2);
        var halfW = Math.min(width * 0.2, sizes[i] * scale / 2);
        var best = null;
        for (var tries = 0; tries < 24; tries++) {
            var x = halfW + width * 0.05 + (width * 0.9 - 2 * halfW) * noise(seed + tries * 13, i * 7 + 2);
            var y = height * (0.07 + 0.86 * noise(seed + tries * 17, i * 11 + 3));
            // Distance to the line's own block, and to the words already set.
            var dx = Math.max(keep.x - x - halfW, 0, x - halfW - keep.x - keep.width);
            var dy = Math.max(keep.y - y, 0, y - keep.y - keep.height);
            var room = Math.hypot(dx, dy) * 1.6;
            if (dx === 0 && dy === 0)
                room = -1;
            for (var j = 0; j < out.length; j++)
                room = Math.min(room, Math.hypot((x - out[j].x) * 0.6, (y - out[j].y) * 1.4));
            if (!best || room > best.room)
                best = { room: room, x: x, y: y };
        }
        out.push({ x: best.x, y: best.y, scale: scale, tilt: (noise(seed, i * 3 + 4) - 0.5) * 34 });
    }
    return out;
}

// ── Space ───────────────────────────────────────────────────────────────────
// 4x4 matrices as plain arrays, row by row, for the scenes with depth. x runs
// right, y down, z towards the viewer; angles are in degrees.
function moved(x, y, z) { return [1, 0, 0, x, 0, 1, 0, y, 0, 0, 1, z, 0, 0, 0, 1]; }
function turnedX(angle) {
    var a = angle * Math.PI / 180, c = Math.cos(a), s = Math.sin(a);
    return [1, 0, 0, 0, 0, c, -s, 0, 0, s, c, 0, 0, 0, 0, 1];
}
function turnedY(angle) {
    var a = angle * Math.PI / 180, c = Math.cos(a), s = Math.sin(a);
    return [c, 0, s, 0, 0, 1, 0, 0, -s, 0, c, 0, 0, 0, 0, 1];
}
function turnedZ(angle) {
    var a = angle * Math.PI / 180, c = Math.cos(a), s = Math.sin(a);
    return [c, -s, 0, 0, s, c, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];
}
function scaled(k) { return [k, 0, 0, 0, 0, k, 0, 0, 0, 0, k, 0, 0, 0, 0, 1]; }
// Seen from `distance` in front of z = 0, with the middle of the view at x, y.
function lens(distance, x, y) {
    return [1, 0, -x / distance, x, 0, 1, -y / distance, y, 0, 0, 1, 0, 0, 0, -1 / distance, 1];
}
// b, then a. Written out: the 3D scenes do this some thousand times a second.
function times(a, b) {
    var b0 = b[0], b1 = b[1], b2 = b[2], b3 = b[3], b4 = b[4], b5 = b[5], b6 = b[6], b7 = b[7],
        b8 = b[8], b9 = b[9], b10 = b[10], b11 = b[11], b12 = b[12], b13 = b[13], b14 = b[14], b15 = b[15];
    var p = a[0], q = a[1], r = a[2], s = a[3], e = a[4], f = a[5], g = a[6], h = a[7], i = a[8], j = a[9], k = a[10], l = a[11];
    var x = p * b0 + q * b4 + r * b8 + s * b12, y = p * b1 + q * b5 + r * b9 + s * b13, z = p * b2 + q * b6 + r * b10 + s * b14, w = p * b3 + q * b7 + r * b11 + s * b15;
    p = a[12]; q = a[13]; r = a[14]; s = a[15];
    return [x, y, z, w,
            e * b0 + f * b4 + g * b8 + h * b12, e * b1 + f * b5 + g * b9 + h * b13, e * b2 + f * b6 + g * b10 + h * b14, e * b3 + f * b7 + g * b11 + h * b15,
            i * b0 + j * b4 + k * b8 + l * b12, i * b1 + j * b5 + k * b9 + l * b13, i * b2 + j * b6 + k * b10 + l * b14, i * b3 + j * b7 + k * b11 + l * b15,
            p * b0 + q * b4 + r * b8 + s * b12, p * b1 + q * b5 + r * b9 + s * b13, p * b2 + q * b6 + r * b10 + s * b14, p * b3 + q * b7 + r * b11 + s * b15];
}
// Boxes in the order to draw them in, so that each covers what is behind it. How far
// off their middles are doesn't say: of two side by side the one reaching further
// forward may well be the one that is covered. What does is a plane between the two:
// the one on the viewer's side of it is in front. Each is { e, w, h, d, x, y, z, key,
// under }: its matrix before a viewer at 0, 0, `far`, half its own sizes, how far it
// reaches each way from its middle, and how far forward it is if nothing else decides. What is `under` everything comes first, by `key` alone.
function fromBehind(boxes, far) {
    var list = boxes.slice().sort(function (p, q) { return p.key - q.key || p.i - q.i; }), n = list.length, first = 0;
    while (first < n && list[first].under)
        first++;
    for (var i = first; i < n; i++) {
        var b = list[i], e = b.e, x = b.x, y = b.y, z = b.z;
        // About the box it fills on the page.
        var k0 = far / Math.max(far * 0.05, far - e[11] + z), k1 = far / Math.max(far * 0.05, far - e[11] - z);
        b.x0 = Math.min((e[3] - x) * k0, (e[3] - x) * k1); b.x1 = Math.max((e[3] + x) * k0, (e[3] + x) * k1);
        b.y0 = Math.min((e[7] - y) * k0, (e[7] - y) * k1); b.y1 = Math.max((e[7] + y) * k0, (e[7] + y) * k1);
        b.behind = 0;
        b.covers = [];
    }
    var any = false;
    for (i = first; i < n; i++) {
        for (var j = i + 1; j < n; j++) {
            var p = list[i], q = list[j];
            if (p.x1 <= q.x0 || q.x1 <= p.x0 || p.y1 <= q.y0 || q.y1 <= p.y0)
                continue;
            var side = before(p, q, far);
            // q is in front of p, as the list has it, unless found otherwise.
            if (side > 0) {
                p.covers.push(q);
                q.behind++;
                any = true;
            } else if (side < 0) {
                q.covers.push(p);
                p.behind++;
            }
        }
    }
    if (!any)
        return list;
    // From the front: the nearest that nothing still left covers, again and again.
    var out = [], left = list.slice(first);
    while (left.length > 0) {
        for (i = left.length - 1; i > 0 && left[i].behind > 0; i--) {}
        // Each covering the next, round in a ring: the nearest, then.
        if (left[i].behind > 0)
            i = left.length - 1;
        var next = left.splice(i, 1)[0];
        out.push(next);
        for (j = 0; j < next.covers.length; j++)
            next.covers[j].behind--;
    }
    return list.slice(0, first).concat(out.reverse());
}
// 1 if a side of box a has b beyond it and shows that a is in front, -1 if b is, 0 if
// no side of it lies between them.
function before(a, b, far) {
    var said = faces(a, b, far), back = faces(b, a, far);
    said |= back >> 1 | (back & 1) << 1;
    // Neither can cover the other: no matter which is first.
    if (said > 0)
        return said === 1 ? 1 : said === 2 ? -1 : 0;
    // Turned against each other there may still be a plane between two of their edges.
    var m = a.e, o = b.e;
    for (var k = 0; k < 3; k++) {
        for (var l = 0; l < 3; l++) {
            var x = m[4 + k] * o[8 + l] - m[8 + k] * o[4 + l], y = m[8 + k] * o[l] - m[k] * o[8 + l], z = m[k] * o[4 + l] - m[4 + k] * o[l];
            if (x * x + y * y + z * z < 1e-6)
                continue;
            var one = Math.abs(x * m[0] + y * m[4] + z * m[8]) * a.w + Math.abs(x * m[1] + y * m[5] + z * m[9]) * a.h + Math.abs(x * m[2] + y * m[6] + z * m[10]) * a.d;
            var two = Math.abs(x * o[0] + y * o[4] + z * o[8]) * b.w + Math.abs(x * o[1] + y * o[5] + z * o[9]) * b.h + Math.abs(x * o[2] + y * o[6] + z * o[10]) * b.d;
            var mid = x * (o[3] - m[3]) + y * (o[7] - m[7]) + z * (o[11] - m[11]);
            if (Math.abs(mid) < one + two)
                continue;
            var eye = (z * far - x * m[3] - y * m[7] - z * m[11]) * (mid < 0 ? -1 : 1);
            // From between the two neither covers the other.
            said |= eye < Math.abs(mid) - two ? 1 : 0;
            said |= eye > one ? 2 : 0;
            if (said === 3)
                return 0;
        }
    }
    return said === 1 ? 1 : said === 2 ? -1 : 0;
}
// What the faces of a tell where all of b is beyond one: 1 if b cannot cover a, 2 if a cannot cover b.
function faces(a, b, far) {
    var m = a.e, o = b.e, dx = o[3] - m[3], dy = o[7] - m[7], dz = o[11] - m[11], said = 0;
    for (var k = 0; k < 3 && said < 3; k++) {
        var x = m[k], y = m[4 + k], z = m[8 + k], own = (k === 0 ? a.w : k === 1 ? a.h : a.d) * (x * x + y * y + z * z);
        var mid = x * dx + y * dy + z * dz;
        var reach = Math.abs(x * o[0] + y * o[4] + z * o[8]) * b.w + Math.abs(x * o[1] + y * o[5] + z * o[9]) * b.h + Math.abs(x * o[2] + y * o[6] + z * o[10]) * b.d;
        // They may sink into each other by a hair.
        if (Math.abs(mid) - reach - own + 0.02 * Math.min(reach, own) + 0.5 < 0)
            continue;
        said |= (z * far - x * m[3] - y * m[7] - z * m[11]) * (mid < 0 ? -1 : 1) > own ? 2 : 1;
    }
    return said;
}
// All of them applied in turn, the last one first.
function chain(list) {
    var m = list[0];
    for (var k = 1; k < list.length; k++)
        m = times(m, list[k]);
    return m;
}
function carried(m, x, y, z) {
    return { x: m[0] * x + m[1] * y + m[2] * z + m[3], y: m[4] * x + m[5] * y + m[6] * z + m[7],
             z: m[8] * x + m[9] * y + m[10] * z + m[11] };
}

// Words gathered into pieces short enough to be read at a glance: up to `most`
// ems wide, unless one word alone is wider. Returns [{ first, last, width }].
function pieces(widths, most, gap) {
    var out = [];
    for (var i = 0; i < widths.length; i++) {
        var last = out[out.length - 1];
        if (last && last.width + gap + widths[i] <= most) {
            last.last = i;
            last.width += gap + widths[i];
        } else {
            out.push({ first: i, last: i, width: widths[i] });
        }
    }
    return out;
}

// Words gathered into pieces that stay long enough to be read: each lasts at
// least `seconds`, as far as its words fit in `most` ems. Returns
// [{ first, last }].
function spells(words, widths, seconds, most) {
    var out = [];
    function wide(piece) {
        var sum = 0;
        for (var i = piece.first; i <= piece.last; i++)
            sum += widths[i];
        return sum;
    }
    function lasts(piece) {
        var next = words[piece.last + 1], end = words[piece.last];
        return (next ? next.t : end.t + end.d) - words[piece.first].t;
    }
    for (var i = 0; i < words.length; i++) {
        var last = out[out.length - 1];
        if (last && lasts(last) < seconds && wide(last) + widths[i] <= most)
            last.last = i;
        else
            out.push({ first: i, last: i });
    }
    // A short one left at the end goes with the one before it.
    if (out.length > 1) {
        var end = out[out.length - 1], before = out[out.length - 2];
        if (lasts(end) < seconds * 0.7 && wide(end) + wide(before) <= most * 1.25) {
            before.last = end.last;
            out.pop();
        }
    }
    return out;
}

// For a song without lyrics: its title and artist by turns, set like lines of a
// song, with room between for pictures. Returns { lines, plan } as the page
// takes them; the same song always gives the same ones.
function songCards(title, artist, off) {
    // Without "(feat. ...)", "- Remastered 2011" and the like.
    function plain(text) {
        return (text || "").replace(/\s*[(\[（【][^)\]）】]*[)\]）】]/g, "").replace(/\s+[-–—]\s+.*$/, "").trim() || (text || "").trim();
    }
    var texts = [plain(title), plain(artist)].filter(function (text, i, all) { return text !== "" && all.indexOf(text) === i; });
    var lines = [], plan = [];
    if (texts.length === 0)
        return { lines: lines, plan: plan };
    var seed = 0;
    for (var c = 0; c < texts[0].length; c++)
        seed = (seed * 31 + texts[0].charCodeAt(c)) % 9973;
    // Only scenes that end with all of the words on the page.
    var whole = scenes.filter(function (scene) { return ["dial", "steps", "horizon", "spiral", "flight", "ribbon", "score", "tower", "drum"].indexOf(scene.id) < 0 && Kit.space[scene.id]?.unit !== "piece" && (scene.kit !== "stage" || ["drawers", "slots", "popup", "keys", "balance"].indexOf(scene.id) >= 0); });
    var on = whole.filter(function (scene) { return (off || []).indexOf(scene.id) < 0; });
    if (on.length === 0)
        on = whole;
    // Every scene once, in an order of the song's own, then round again.
    on = on.map(function (scene, i) { return { id: scene.id, at: noise(seed, i + 3) }; }).sort(function (a, b) { return a.at - b.at; });
    for (var i = 0; i < 60; i++) {
        var text = texts[i % texts.length], time = CARD_FIRST + i * CARD_EVERY;
        var words = text.split(/\s+/), step = Math.min(0.55, 3.2 / words.length);
        lines.push({ time: time, text: text, words: words.map(function (word, k) {
            return { t: time + k * step, d: step, text: word, sp: true };
        }) });
        plan.push({ section: i, scene: on[i % on.length].id, dark: i % 3 !== 0 });
    }
    return { lines: lines, plan: plan };
}
// Seconds: the first of those, from one to the next, and how long one stays.
var CARD_FIRST = 16, CARD_EVERY = 17, CARD_STAYS = 7;

// The last line begun at a time.
function lineAt(lines, time) {
    for (var i = lines.length - 1; i >= 0; i--) {
        if (lines[i].time <= time)
            return i;
    }
    return -1;
}
