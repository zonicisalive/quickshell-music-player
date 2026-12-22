#!/usr/bin/env python3
"""Hear how early or late a song's lyrics are.

Listens to the player's own stream, to the middle of the stereo picture, where
singers are mixed, and looks for the one shift that lands the lyrics on it. Two
ways: by what the words sound like (voices.py), and by syllables starting, for
lyrics in letters the first can't read. The second alone can't tell a rap from
itself a beat or two later. Nothing that is heard is kept or sent anywhere.

The shift is worked out afresh every time: part of it is the player's own clock
being off from its sound, as after a crossfade, so it needn't be the same for a
song from one time to the next.

stdin, one JSON object a line:
  {"song": key, "app": desktop entry, "lines": [{"t", "text", "words"?}]}
  {"now": epoch seconds, "pos": seconds, "playing": bool}   whenever it changes
stdout:
  {"song": key, "shift": seconds}   positive when the lyrics have to wait
"""
import ctypes
import json
import os
import re
import select
import signal
import subprocess
import sys
import threading
import time

try:
    import numpy as np
except ImportError:
    # Without it the lyrics keep the timing they came with.
    sys.exit(0)

import voices

RATE = 22050
HOP = 441               # 50 frames a second
WINDOW = 2048
FPS = RATE / HOP
REACH = 4.0             # seconds either way
STEP = 0.02
LAGS = np.arange(-REACH, REACH + STEP / 2, STEP)
DELAY = 0.025 + WINDOW / RATE / 2   # from a sound to its frame's time stamp
LAG = 5                 # frames compared with as many before them
ENOUGH = 40             # lines after which a clear answer is final
DOZE = 0.2              # seconds of sound taken at a time
FIRST = 40              # seconds heard before the words are looked for


def smooth(x, sigma):
    k = int(4 * sigma) + 1
    g = np.exp(-0.5 * (np.arange(-k, k + 1) / sigma) ** 2)
    if k < 40:
        return np.convolve(x, g / g.sum(), "full")[k:-k]
    # A wide one over a whole song is far quicker by way of its spectrum.
    size = 1 << (len(x) + 2 * k - 1).bit_length()
    return np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(g / g.sum(), size), size)[k:k + len(x)]


def syllables(word):
    return max(1, len(re.findall(r"[aeiouy]+", word.lower())))


def events(lines):
    """When singing should start: [(seconds, weight)] with, for each, when the
    line's other words should, as far as known. A line after a pause says more
    than one that runs on from the last."""
    out, others = [], []
    last = None
    lines = [line for line in lines if re.search(r"\w", line.get("text") or "")]
    for i, line in enumerate(lines):
        if last is None:
            gap = 3.0
        else:
            words = last.get("words")
            if words:
                end = words[-1]["t"] + (words[-1].get("d") or 0.2)
            else:
                end = last["t"] + len(last["text"].split()) * 0.33
            gap = line["t"] - end
        # The first instant of a file is where players and uploads disagree.
        if line["t"] > 0.5:
            out.append((float(line["t"]), 1 + min(2.0, max(0.0, gap))))
            if line.get("words"):
                times = [float(word["t"]) for word in line["words"][1:]]
            else:
                # Spread over the line by how many syllables each has.
                counts = [syllables(word) for word in re.sub(r"\([^)]*\)", "", line["text"]).split()]
                until = lines[i + 1]["t"] if i + 1 < len(lines) else line["t"] + 4
                span = min(until - line["t"], sum(counts) * 0.26) * 0.97
                times = [line["t"] + span * sum(counts[:k]) / sum(counts) for k in range(1, len(counts))]
            others.append(np.array(times))
        last = line
    return np.array(out).reshape(-1, 2), others


class Aligner:
    """Gathers what was heard by its place in the song, and compares."""

    def __init__(self, lines):
        self.events, self.words = events(lines)
        end = (self.events[-1, 0] if len(self.events) else 0) + 30
        self.size = int(end * FPS)
        self.onset = np.zeros(self.size)
        self.level = np.zeros(self.size)
        self.known = np.zeros(self.size, bool)
        self.colour = np.zeros((self.size, 40), np.float32)

    def hear(self, seconds, heard):
        at = int(round(seconds * FPS))
        if 0 <= at < self.size:
            self.level[at], onset, self.colour[at] = heard
            self.known[at] = True
            # A start lies between the frames it was told from.
            self.onset[max(0, at - LAG + 1)] = onset

    def curves(self):
        """One row per line heard in full: how much starts there, per shift."""
        if self.known.sum() < 10 * FPS or not len(self.events):
            return None, None
        known = self.known.astype(float)
        # A frame lost here and there is filled from its neighbours.
        near = smooth(known, 2)
        x = np.where(self.known, self.onset, smooth(self.onset, 2) / np.maximum(near, 1e-3))
        solid = near > 0.25
        weight = np.maximum(smooth(solid.astype(float), 75), 1e-3)
        x = np.where(solid, x, 0)
        base = np.where(solid, x - smooth(x, 75) / weight, 0)
        spread = np.sqrt(np.maximum(smooth(base * base, 150), 0) / np.maximum(smooth(solid.astype(float), 150), 1e-3)) + 1e-6
        z = smooth(np.clip(base / spread, -1.5, 3), 3)
        # How far the voice's level goes up here, over more than half a second
        # either side. It tells most after a pause.
        level = np.where(self.known, self.level, smooth(self.level, 2) / np.maximum(near, 1e-3))
        some = level[solid]
        level = np.where(solid, level, some.mean())
        k = 30
        total = np.concatenate([[0], np.cumsum(level)])
        at = np.arange(k, self.size - k)
        rise = np.zeros(self.size)
        rise[at] = (total[at + k] - 2 * total[at] + total[at - k]) / k
        rise = np.clip(rise / (rise[solid].std() + 1e-6), -2, 2)

        grid = np.arange(self.size) / FPS
        rows, weights = [], []
        for (start, w), words in zip(self.events, self.words):
            a, b = start - REACH, start + REACH
            i, j = max(0, int(a * FPS)), int(b * FPS) + 1
            if j >= self.size or not solid[i:j].all():
                continue
            row = np.interp(start + LAGS, grid, z, left=0)
            row += 0.6 * min(1.0, w - 1) * np.interp(start + LAGS, grid, rise, left=0)
            if len(words):
                row += 0.6 * np.interp(words[:, None] + LAGS, grid, z, left=0).sum(0) / np.sqrt(len(words))
            rows.append(row)
            weights.append(w)
        if not rows:
            return None, None
        return np.array(rows), np.array(weights)

    @staticmethod
    def peak(rows, weights):
        total = weights @ rows / np.sqrt((weights ** 2).sum())
        # Small errors are far more common than large ones.
        judged = total - 0.12 * np.abs(LAGS)
        best = int(np.argmax(judged))
        others = judged[np.abs(LAGS - LAGS[best]) > 0.3]
        return LAGS[best], judged[best], judged[best] - others.max()

    def shift(self):
        """(shift, lines heard, clear) or None."""
        rows, weights = self.curves()
        if rows is None or len(rows) < 8:
            return None
        shift, height, lead = self.peak(rows, weights)
        # Two halves of the evidence have to say the same.
        one, two = self.peak(rows[::2], weights[::2])[0], self.peak(rows[1::2], weights[1::2])[0]
        agree = abs(one - shift) < 0.2 and abs(two - shift) < 0.2
        # Over a hundred songs' worth of scrambled lyric times never got this far.
        clear = height > 2.4 and lead > 0.9 and agree
        return float(shift), len(rows), clear, float(height), float(lead), float(one), float(two)


class Ear:
    """Turns stereo sound into how strongly a voice is starting, frame by frame."""

    def __init__(self):
        # Above most instruments' body, up to where consonants are.
        edges = np.geomspace(775, 7750, 19)
        freqs = np.fft.rfftfreq(WINDOW, 1 / RATE)
        bands = np.stack([((freqs >= a) & (freqs < b)).astype(np.float32) for a, b in zip(edges[:-1], edges[1:])])
        self.bands = bands / np.maximum(bands.sum(1, keepdims=True), 1)
        # All there is to hear, for the words. The lowest are thinner than what
        # can be told apart, and take the nearest.
        edges = np.geomspace(60, 10000, 41)
        wide = np.stack([((freqs >= a) & (freqs < b)).astype(np.float32) for a, b in zip(edges[:-1], edges[1:])])
        for k in np.where(wide.sum(1) == 0)[0]:
            wide[k, np.argmin(np.abs(freqs - np.sqrt(edges[k] * edges[k + 1])))] = 1
        self.wide = wide / wide.sum(1, keepdims=True)
        self.window = np.hanning(WINDOW).astype(np.float32)
        self.sound = np.zeros((WINDOW, 2), np.float32)
        self.past = []

    def hear(self, sound):
        """What was heard in each HOP of some sound, which is a whole number of them."""
        self.sound = np.concatenate([self.sound[-WINDOW:], sound])
        count = len(sound) // HOP
        first = len(self.sound) - count * HOP - WINDOW + HOP
        frames = np.stack([self.sound[first + k * HOP:first + k * HOP + WINDOW] for k in range(count)])
        left, right = frames[:, :, 0], frames[:, :, 1]
        middle = np.abs(np.fft.rfft((left + right) / 2 * self.window)) ** 2
        side = np.abs(np.fft.rfft((left - right) / 2 * self.window)) ** 2
        whole = self.voice(middle @ self.wide.T, side @ self.wide.T)
        return [(*self.weigh(*frame), colour) for *frame, colour in zip(middle @ self.bands.T, side @ self.bands.T, whole)]

    @staticmethod
    def voice(middle, side):
        return np.log(np.maximum(middle - side, 0.02 * middle) + 1e-6)

    def weigh(self, middle, side):
        level = self.voice(middle, side)
        self.past = (self.past + [level])[-2 * LAG:]
        if len(self.past) < 2 * LAG:
            return float(level.mean()), 0.0
        return float(level.mean()), float(np.maximum(sum(self.past[LAG:]) - sum(self.past[:LAG]), 0).mean()) / LAG


class Reader:
    """Looks for the words in what an Aligner has heard so far, now and then and
    beside the listening: it takes a second or two."""

    def __init__(self, lines, model):
        self.lines = [line for line in lines if re.search(r"\w", line.get("text") or "")]
        self.model = model
        self.next = FIRST
        self.work = None
        self.found = None       # the last answer, with the seconds heard for it
        self.clear = []         # clear ones, as (shift, seconds heard)

    def look(self, aligner):
        """A shift once it is sure, else None."""
        if self.model is None:
            return None
        if self.work:
            if self.work.is_alive():
                return None
            self.work = None
            if self.found and self.found[0] and self.found[0][1]:
                (shift, _, height, lead, _), seconds = self.found
                # Twice the same, or as clear as only the right place has been.
                sure = height > 3 and lead > 2.4 or any(abs(at - shift) < 0.25 for at, _ in self.clear)
                self.clear.append((shift, seconds))
                if sure:
                    # One look differs a little from the next.
                    return float(np.median([at for at, _ in self.clear]))
            return None
        seconds = aligner.known.sum() / FPS
        if seconds >= self.next:
            self.next = seconds * 1.3
            self.work = threading.Thread(target=self.read, args=(aligner.colour.copy(), aligner.known.copy(), seconds), daemon=True)
            self.work.start()
        return None

    def read(self, colour, known, seconds):
        self.found = voices.place(self.lines, colour, known, self.model), seconds

    def allows(self, shift):
        """Whether a shift found otherwise is at all likely by the words."""
        if self.model is None or not self.found:
            return self.model is None
        if self.found[0] is None:
            return True
        standing = self.found[0][4]
        return abs(shift) <= -voices.LAGS[0] and np.interp(shift, voices.LAGS, standing) > standing.max() - 0.7


def die_with_parent():
    """Run in the recorder: end it when this script ends, however that happens."""
    try:
        ctypes.CDLL(None).prctl(1, signal.SIGKILL)
    except (OSError, AttributeError):
        pass


class Listener:
    """The player's stream, as blocks of stereo sound with when they came."""

    def __init__(self, app):
        self.process = None
        node = self.node(app)
        if node:
            self.process = subprocess.Popen(
                ["pw-record", "--target", node, "--rate", str(RATE), "--channels", "2",
                 "--format", "f32", "--latency", "20ms", "--raw", "-"],
                stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, bufsize=0,
                preexec_fn=die_with_parent)

    @staticmethod
    def node(app):
        sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "cava"))
        try:
            from resolve_audio_source import resolve_source
            found = resolve_source(app)
        except Exception:
            return ""
        # Everything the computer plays at once is no use.
        return "" if found == "auto" or found.endswith(".monitor") else found

    def stop(self):
        if self.process:
            self.process.kill()
            self.process.wait()
            self.process = None


def main():
    ear = aligner = listener = reader = None
    try:
        model = voices.taught()
    except (OSError, KeyError, ValueError):
        model = None
    song, app, lines = "", "", []
    clock = None            # (epoch seconds, position, playing)
    shift, settled, looked = 0.0, 0, 0.0
    paced = 0.0             # when the last frame came, evened out
    told = []               # clear answers so far, as (shift, lines)
    rest = b""
    typed = b""
    stdin = sys.stdin.fileno()
    size = HOP * 8
    dozing = 0.0            # until when the sound is left to gather

    def fresh():
        nonlocal ear, aligner, reader, settled, looked, rest, told
        ear, aligner, settled, looked, rest, told = Ear(), Aligner(lines), 0, time.time(), b"", []
        reader = Reader(lines, model)

    while True:
        wanted = bool(aligner) and settled < 2 and clock is not None and clock[2] and len(aligner.events) >= 8
        if wanted and not listener:
            listener = Listener(app)
            if not listener.process:
                # Try again later: the stream may not be there yet.
                listener = None
                wanted = False
            ear, rest = Ear(), b""
        elif listener and not wanted:
            listener.stop()
            listener = None

        left = dozing - time.time() if listener else 0
        inputs = [stdin] + ([listener.process.stdout.fileno()] if listener and left <= 0 else [])
        ready, _, _ = select.select(inputs, [], [], left if left > 0 else 2.0)

        if stdin in ready:
            data = os.read(stdin, 1 << 16)
            if not data:
                break
            typed += data
            *whole, typed = typed.split(b"\n")
            for raw in whole:
                try:
                    message = json.loads(raw)
                except ValueError:
                    continue
                if "song" in message:
                    song, app, lines = message["song"], message.get("app", ""), message.get("lines") or []
                    shift, clock = 0.0, None
                    if listener:
                        listener.stop()
                        listener = None
                    fresh()
                elif "pos" in message:
                    now = (float(message["now"]), float(message["pos"]), bool(message["playing"]))
                    if clock and clock[2]:
                        jump = now[1] - (clock[1] + now[0] - clock[0])
                        # After a jump the player's clock may be off by another amount.
                        if abs(jump) > 0.35 and aligner:
                            fresh()
                    clock = now

        if listener and listener.process and listener.process.stdout.fileno() in ready:
            data = os.read(listener.process.stdout.fileno(), 1 << 16)
            arrived = time.time()
            if not data:
                listener.stop()
                listener = None
                time.sleep(0.5)
                continue
            rest += data
            # What had gathered says nothing of when it came; the next burst does.
            if dozing:
                dozing = 0.0
                continue
            dozing = arrived + DOZE
            count = len(rest) // size
            # Sound comes in bursts; its own pace is steady.
            due = paced + count / FPS
            paced = arrived if abs(arrived - due) > 0.2 else due + 0.02 * count * (arrived - due)
            sound = np.frombuffer(rest[:count * size], "<f4").reshape(-1, 2)
            for k, heard in enumerate(ear.hear(sound) if count else []):
                if clock and clock[2]:
                    when = paced - (count - 1 - k) / FPS - DELAY
                    aligner.hear(clock[1] + when - clock[0], heard)
            rest = rest[count * size:]

        if listener and time.time() - looked > 2.5:
            looked = time.time()
            read = reader.look(aligner)
            if read is not None:
                if abs(read - shift) > 0.06:
                    shift = read
                    print(json.dumps({"song": song, "shift": round(shift, 2), "by": "words"}), flush=True)
                # Once more with twice as much heard, then it is final.
                settled = 2 if reader.clear[-1][1] > 2 * reader.clear[0][1] or reader.clear[-1][1] > 120 else 0
                continue
            # The words have said it; the syllables have nothing to add.
            if reader.clear:
                continue
            found = aligner.shift()
            if found and found[2] and reader.allows(found[0]):
                # Told twice, the second time by more lines.
                sure = any(n < found[1] and abs(at - found[0]) < 0.1 for at, n in told)
                told.append((found[0], found[1]))
                if not sure:
                    continue
                if abs(found[0] - shift) > 0.06:
                    shift = found[0]
                    print(json.dumps({"song": song, "shift": round(shift, 2), "lines": found[1]}), flush=True)
                    settled = 0
                elif found[1] >= ENOUGH:
                    settled += 1
    if listener:
        listener.stop()


if __name__ == "__main__":
    main()
