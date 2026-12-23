"""Find where the words of some lyrics are in a song, by what their letters sound like.

There is no speech model in this. A hiss, a stop, a hum and an open vowel each
colour the sound in a way of their own. For every shift of the lyrics the letters
are laid over the song, and settle where they fit best. How well they do is told
in two ways:

  known   by what the letters sound like in other songs (voices.npz: the mean
          colour of each kind of sound in a few, and how much it varies). Mostly
          this knows voice from no voice, so it finds the right place, roughly.
  own     by what they sound like in this one, learned from where they fall, over
          and over. Only at the right shift do the same letters keep falling on the
          same sounds. It is exact, but may take to a wrong place on its own.
"""
import os
import re

import numpy as np

FPS = 50                # frames a second it works in
KINDS = ["S", "SH", "F", "T", "N", "L", "I", "E", "A", "O", ""]     # "" is no voice
QUIET = len(KINDS) - 1
# How long each takes next to the others.
LENGTH = {"S": 1, "SH": 1, "F": .7, "T": .6, "N": .8, "L": .7, "I": 1.3, "E": 1.3, "A": 1.6, "O": 1.6}
SPELT = [(kind, re.compile(how)) for kind, how in [
    ("SH", r"tch|sh|ch|j"), ("F", r"th|ph"), ("N", r"ng"), ("I", r"ee|ea|ie"), ("E", r"ai|ay|ei|ey"),
    ("O", r"oo|au|aw|oa|ou$"), ("A", r"ou|ow"), ("S", r"c(?=[eiy])|s+|z+|x"), ("F", r"ff?|v|h"),
    ("T", r"tt|ck|[tkcqpdbg]"), ("N", r"[nm]+"), ("L", r"ll|rr|[lrw]|y(?=[aeiou])"), ("", r"e$"),
    ("I", r"[iy]"), ("E", r"e"), ("A", r"a"), ("O", r"[ou]")]]


def sounds(word):
    word = re.sub(r"[^a-z]", "", word.lower())
    out, i = [], 0
    while i < len(word):
        for kind, how in SPELT:
            found = how.match(word, i)
            if found:
                if kind:
                    out.append(kind)
                i = found.end()
                break
        else:
            i += 1
    return out


def syllables(word):
    return max(1, len(re.findall(r"[aeiouy]+", word.lower())))


def spread(lines):
    """[(line, seconds, length, word)], guessed where only the line's time is known."""
    out = []
    lines = [(i, line) for i, line in enumerate(lines) if re.search(r"\w", line.get("text") or "")]
    for k, (i, line) in enumerate(lines):
        start = float(line["t"])
        if line.get("words"):
            out += [(i, float(word["t"]), float(word.get("d") or 0.2), word["text"]) for word in line["words"]]
            continue
        # What is in brackets is mostly sung by someone else, over the rest.
        words = re.sub(r"\([^)]*\)", "", line["text"]).split() or line["text"].split()
        counts = [syllables(word) for word in words]
        until = float(lines[k + 1][1]["t"]) if k + 1 < len(lines) else start + 4
        span = max(0.1, min(until - start, sum(counts) * 0.26) * 0.97)
        for n, word in enumerate(words):
            out.append((i, start + span * sum(counts[:n]) / sum(counts), span * counts[n] / sum(counts), word))
    return out


class Script:
    """The lyrics as a row of sounds with about when each should come."""

    def __init__(self, lines):
        kinds, times, owner, self.words = [], [], [], []
        for line, start, length, text in spread(lines):
            parts = sounds(text)
            if not parts:
                continue
            total = sum(LENGTH[part] for part in parts)
            # There may be a pause before any word.
            kinds.append(QUIET)
            times.append(start)
            owner.append(len(self.words))
            at = start
            for part in parts:
                kinds.append(KINDS.index(part))
                times.append(at)
                owner.append(len(self.words))
                at += LENGTH[part] / total * length
            self.words.append((line, start))
        self.kinds = np.array(kinds, int)
        self.times = np.array(times, float)
        self.owner = np.array(owner, int)


def smooth(x, sigma):
    """Along the first axis, by way of the spectrum."""
    k = int(4 * sigma) + 1
    g = np.exp(-0.5 * (np.arange(-k, k + 1) / sigma) ** 2)
    size = 1 << (len(x) + 2 * k - 1).bit_length()
    spectrum = np.fft.rfft(g / g.sum(), size)
    return np.fft.irfft(np.fft.rfft(x, size, axis=0) * spectrum.reshape((-1,) + (1,) * (x.ndim - 1)), size, axis=0)[k:k + len(x)]


def colours(levels, known):
    """Loudness per band (log) next to what is usual there, and how it changes."""
    share = np.maximum(smooth(known.astype(float), 1.2 * FPS), 1e-3)[:, None]
    flat = (levels - smooth(levels * known[:, None], 1.2 * FPS) / share) * known[:, None]
    flat /= flat[known].std(0) + 1e-6
    change = np.zeros_like(flat)
    change[2:-2] = flat[4:] - flat[:-4]
    return (np.concatenate([flat, change], 1) * known[:, None]).astype(np.float32)


def taught():
    """What letters sound like in other songs, for fit()."""
    with np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), "voices.npz")) as file:
        means, within = file["means"].astype(float), file["within"].astype(float)
    to = np.linalg.solve(within, means.T)
    return to, 0.5 * (means * to.T).sum(1)


def fit(script, x, known, lags, free=0.4, rounds=3, model=None):
    """(score for every lag, [seconds of every word] for every lag). `free` is how
    far a word may be from where the lyrics have it. With a `model` one round does."""
    lags = np.round(np.asarray(lags) * FPS).astype(int)
    start = int((script.times[0] - free) * FPS) - 2
    end = int((script.times[-1] + free) * FPS) + 12
    n, count, dims = end - start, len(lags), x.shape[1]
    # What each lag has at the lyrics' own time.
    at = np.arange(start, end)[None] + lags[:, None]
    inside = (at >= 0) & (at < len(x))
    at = np.clip(at, 0, len(x) - 1)
    there = known[at] & inside
    heard = x[at] * there[..., None]

    kinds, states = script.kinds, len(script.kinds)
    when = script.times * FPS - start
    quiet = kinds == QUIET
    low = np.round(when - free * FPS).astype(int)
    high = np.round(when + free * FPS).astype(int)
    # A pause lasts from the sound before it to the one after.
    q = np.where(quiet)[0]
    low[q[1:]] = low[q[1:] - 1]
    high[q] = high[q + 1]
    low[0] = 0
    high[-1] = n
    low = np.minimum.accumulate(low[::-1])[::-1]
    high = np.maximum.accumulate(high)
    first = np.searchsorted(high, np.arange(n))             # states still allowed
    last = np.searchsorted(low, np.arange(n), "right")
    band = int((last - first).max()) + 2
    stay = np.where(quiet, -0.05, -0.35)
    go = -1.0

    # To begin with every sound is where the lyrics have it.
    label = np.full(n, QUIET)
    begin = np.clip(np.round(when).astype(int), 0, n - 1)
    for j in range(states):
        if not quiet[j]:
            until = begin[j + 1] if j + 1 < states else begin[j] + 3
            label[begin[j]:max(begin[j] + 1, min(until, begin[j] + 10))] = kinds[j]
    labels = np.repeat(label[None], count, 0)

    pad = band + 2
    kinds_ = np.concatenate([kinds, np.full(pad, QUIET)])
    stay_ = np.concatenate([stay, np.zeros(pad)]).astype(np.float32)
    # Whether the state before is a pause, which may be left out.
    skip_ = np.concatenate([[False, False], quiet[1:-1], np.zeros(pad, bool)])
    scores = path = None
    for _ in range(rounds):
        gain = np.zeros((count, n, len(KINDS)), np.float32)
        for c in range(count):
            z, on = heard[c], there[c]
            if model is not None:
                gain[c] = (z @ model[0] - model[1]) * on[:, None] * 0.6
                continue
            hot = np.zeros((n, len(KINDS)), np.float32)
            hot[np.arange(n), labels[c]] = 1
            hot *= on[:, None]
            size = hot.sum(0)
            mean = z.sum(0) / max(1, on.sum())
            means = (hot.T @ z + 10 * mean) / (size[:, None] + 10)
            # What is left within the kinds.
            within = z.T @ z / max(1, on.sum()) - (means * (size / max(1, size.sum()))[:, None]).T @ means
            to = np.linalg.solve(within + 0.05 * np.eye(dims), (means - mean).T)
            gain[c] = (z @ to - 0.5 * ((means + mean) * to.T).sum(1)) * on[:, None] * 0.6

        best = np.full((count, band + 2), -1e9, np.float32)     # best[:, 2 + k]: state first[i] + k
        best[:, 2] = 0
        back = np.zeros((n, count, band), np.int8)
        for i in range(n):
            f = first[i]
            moved = f - first[i - 1] if i else 0
            if moved:
                best[:, 2:-moved] = best[:, 2 + moved:].copy() if moved < band else -1e9
                best[:, -moved:] = -1e9
            w = last[i] - f
            here = best[:, 2:2 + w] + stay_[f:f + w]
            one = best[:, 1:1 + w] + go
            two = np.where(skip_[f:f + w], best[:, :w] + go, -1e9)
            choice = np.zeros((count, w), np.int8)
            better = one > here
            here = np.where(better, one, here)
            choice[better] = 1
            better = two > here
            here = np.where(better, two, here)
            choice[better] = 2
            here += gain[:, i, kinds_[f:f + w]]
            best[:, 2:] = -1e9
            best[:, 2:2 + w] = here
            back[i, :, :w] = choice
        w = last[n - 1] - first[n - 1]
        k = best[:, 2:2 + w].argmax(1)
        scores = best[np.arange(count), 2 + k] / np.maximum(1, there.sum(1))
        state = first[n - 1] + k
        path = np.zeros((n, count), int)
        each = np.arange(count)
        for i in range(n - 1, -1, -1):
            path[i] = state
            state = np.maximum(0, state - back[i, each, np.clip(state - first[i], 0, band - 1)])
        labels = kinds[path].T
    # When each word begins: its first frame that isn't a pause.
    found = np.full((count, len(script.words)), np.nan)
    frames = np.arange(n)
    for c in range(count):
        p = path[:, c]
        sung = ~quiet[p]
        who, where = np.unique(script.owner[p[sung]], return_index=True)
        found[c, who] = (frames[sung][where] + start + lags[c]) / FPS
    return scores, found


LAGS = np.arange(-3, 3.01, 0.1)


def standing(scores):
    """How far each stands out from the others, evened out a little."""
    even = np.convolve(np.pad(scores, 1, "edge"), [0.25, 0.5, 0.25], "valid")
    return (even - even.mean()) / (even.std() + 1e-9)


def place(lines, levels, known, model):
    """(shift, clear, how it stands, by how much it leads, all standings) or None."""
    # Only lines that were heard whole, wherever they are.
    heard = np.concatenate([[0], np.cumsum(known)])
    use = []
    for line in lines:
        a, b = int((line["t"] + LAGS[0]) * FPS), int((line["t"] + LAGS[-1] + 2) * FPS)
        a = max(0, a)
        if b < len(known) and heard[b] - heard[a] > 0.95 * (b - a):
            use.append(line)
    script = Script(use)
    if len(use) < 8 or len(script.words) < 40:
        return None
    x = colours(levels, known)
    rough = standing(fit(script, x, known, LAGS, rounds=1, model=model)[0])
    top = int(rough.argmax())
    lead = rough[top] - rough[np.abs(LAGS - LAGS[top]) > 0.45].max()
    # At the very end it may only be on its way up to somewhere further off.
    if not (rough[top] > 2.3 and lead > 1.4 and abs(LAGS[top]) < 2.75):
        return float(LAGS[top]), False, float(rough[top]), float(lead), rough
    # The exact place is near there.
    near = LAGS[top] + np.arange(-0.4, 0.41, 0.05)
    own = fit(script, x, known, near)[0]
    both = np.interp(near, LAGS, rough) + 0.5 * (own - own.mean()) / (own.std() + 1e-9)
    return float(near[int(both.argmax())]), True, float(rough[top]), float(lead), rough


def choose(readings, levels, known, model, lags=LAGS, handicap=None, exact=True):
    """The same lines timed in several ways, some of which run away from the song:
    which of them, and how far off, has the words where they are heard.

    (reading, shift, height, lead) or None. Height and lead are as in place(),
    over all readings; one that puts the words in the same place is no rival."""
    base, reach = readings[0], max(abs(lags[0]), abs(lags[-1]))
    sung = [k for k, line in enumerate(base) if re.search(r"\w", line.get("text") or "")]
    heard = np.concatenate([[0], np.cumsum(known)])
    use = []
    for n, k in enumerate(sung):
        # Heard whole, however the reading, give or take half a second at the
        # ends: what is missing counts for nothing.
        begins = [reading[k]["t"] for reading in readings]
        ends = [min(reading[sung[n + 1]]["t"] if n + 1 < len(sung) else 1e9, reading[k]["t"] + 4) for reading in readings]
        a, b = max(0, int((min(begins) - 0.5) * FPS)), int((max(ends) + 0.5) * FPS)
        if b < len(known) and heard[b] - heard[a] > 0.95 * (b - a):
            use.append(k)
    if len(use) < 5:
        return None
    scripts = [Script([reading[k] for k in use]) for reading in readings]
    if len(scripts[0].words) < 24:
        return None
    x = colours(levels, known)
    raw = np.stack([fit(script, x, known, lags, rounds=1, model=model)[0] for script in scripts])
    even = np.stack([np.convolve(np.pad(row, 1, "edge"), [0.25, 0.5, 0.25], "valid") for row in raw])
    even = (even - even[0].mean()) / (even[0].std() + 1e-9)
    if handicap is not None:
        even = even - np.asarray(handicap)[:, None]
    # Where each has the words, next to where the first would without a shift.
    away = np.array([np.median([reading[k]["t"] - base[k]["t"] for k in use]) for reading in readings])
    where = away[:, None] + np.asarray(lags)[None]
    which, lag = np.unravel_index(even.argmax(), even.shape)
    apart = np.abs(where - where[which, lag]) > 0.45
    if lag in (0, len(lags) - 1) or not apart.any():
        return None
    height, lead = float(even[which, lag]), float(even[which, lag] - even[apart].max())
    shift = float(lags[lag])
    if exact:
        near = shift + np.arange(-0.3, 0.31, 0.05)
        own = fit(scripts[which], x, known, near)[0]
        both = np.interp(near, lags, even[which]) + 0.5 * (own - own.mean()) / (own.std() + 1e-9)
        shift = float(near[int(both.argmax())])
    return int(which), shift, height, lead
