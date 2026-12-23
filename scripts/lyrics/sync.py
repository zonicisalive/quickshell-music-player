#!/usr/bin/env python3
"""Hear how early or late a song's lyrics are.

Listens to the player's own stream, to the middle of the stereo picture, where
singers are mixed, and looks for the one shift that lands the lyrics on it.
Three ways: with a small speech model on the graphics card, where it is installed
(letters.py), by what the words sound like (voices.py), and by syllables
starting, for lyrics in letters the others can't read. The last alone can't tell
a rap from itself a beat or two later. Nothing heard is kept or sent anywhere.

Lyrics may also run away from a song, made for another release or stretched, and
then no one shift will do. Other versions' times come along with the lines, and
the ones that keep landing on the words are the ones to go by.

The shift is worked out afresh every time: part of it is the player's own clock
being off from its sound, as after a crossfade, so it needn't be the same for a
song from one time to the next. What was found before is a guess to begin with,
and takes less to be believed.

stdin, one JSON object a line:
  {"song": key, "app": desktop entry, "lines": [{"t", "text", "words"?}],
   "timings"?: [[seconds of every line], ...], "guess"?: [shift, seconds more a second]}
  {"now": epoch seconds, "pos": seconds, "playing": bool}   whenever it changes
stdout:
  {"song": key, "points": [[seconds in the lyrics, shift], ...], "line": [shift, seconds more a second]}
  positive when the lyrics have to wait; the shift goes straight from point to
  point. "line" is the same in short, to keep.
"""
import ctypes
import fcntl
import json
import os
import re
import select
import signal
import struct
import subprocess
import sys
import threading
import time

try:
    import numpy as np
except ImportError:
    # Without it the lyrics keep the timing they came with.
    sys.exit(0)

import letters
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
FIRST = 20              # seconds heard before the words are looked for
LAST = 140              # seconds heard after which what was found stays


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

    def __init__(self, lines, timings, model, guess=None, prefer=0):
        self.lines = lines
        # The lines by each version's times; words timed one by one need no other.
        self.readings = [lines]
        if not any(line.get("words") for line in lines):
            self.readings += [[dict(line, t=t) for line, t in zip(lines, times)]
                              for times in timings if len(times) == len(lines)]
        self.prefer = prefer if prefer < len(self.readings) else 0
        self.guess = guess
        if guess and not prefer and len(self.readings) > 1:
            # The version that ran along the song like the last time.
            times = np.array([line["t"] for line in lines])
            rates = [np.polyfit(times, np.array([line["t"] for line in reading]) - times, 1)[0] for reading in self.readings]
            self.prefer = int(np.argmin(np.abs(np.array(rates) - guess[1])))
        self.model = model
        self.next = FIRST
        self.work = None
        self.found = None       # the last answer, None if there was none, and the seconds heard for it
        self.before = None      # the shift there, height and lead of the one before
        self.told = 0           # seconds heard for the last that was sure

    def at(self, reading, seconds):
        """How much later than written a version has the lines about there."""
        line = min(range(len(self.lines)), key=lambda k: abs(self.lines[k]["t"] - seconds))
        return self.readings[reading][line]["t"] - self.lines[line]["t"]

    def look(self, aligner):
        """(reading, shift) once it is sure, else None."""
        if self.model is None:
            return None
        if self.work:
            if self.work.is_alive():
                return None
            self.work = None
            answer, seconds, place = self.found
            before, self.before = self.before, None
            if not answer:
                return None
            reading, shift, height, lead = answer
            here = shift + self.at(reading, place)
            self.before = here, height, lead
            # Clear by itself, or the same twice. Not one of a hundred of these
            # was wrong where the right place was among the choices.
            sure = height > 2.4 and lead > 1.2
            for other in [before] + ([(self.guess[0] + self.guess[1] * place, 9, 9)] if self.guess else []):
                sure = sure or (other is not None and abs(other[0] - here) < 0.25
                                and min(other[1], height) > 1.6 and min(other[2], lead) > 0.5)
            if sure:
                self.told = seconds
                self.prefer = reading
                return reading, shift
            return None
        seconds = aligner.known.sum() / FPS
        if seconds >= self.next:
            self.next = seconds * 1.25
            place = np.flatnonzero(aligner.known)[-1] / FPS
            self.work = threading.Thread(target=self.read, args=(aligner.colour.copy(), aligner.known.copy(), seconds, place), daemon=True)
            self.work.start()
        return None

    def read(self, colour, known, seconds, place):
        # Something has to speak against the times gone by so far.
        handicap = [0 if k == self.prefer else 0.15 for k in range(len(self.readings))]
        self.found = voices.choose(self.readings, colour, known, self.model, handicap=handicap), seconds, place

    def near(self):
        """How far off the lyrics were where it last looked, if it had an idea."""
        if not self.found or not self.found[0] or self.found[0][3] < 0.4:
            return None
        return self.found[0][1] + self.at(self.found[0][0], self.found[2])

    def allows(self, shift, place):
        """Whether a shift found otherwise is at all likely by the words."""
        if self.model is None or not self.found:
            return self.model is None
        answer = self.found[0]
        return not answer or answer[3] < 0.5 or abs(answer[1] + self.at(answer[0], place) - shift) < 0.4

    def points(self, reading, shift):
        """The shift along the song, by a version's times."""
        later = np.array([(a["t"], b["t"] - a["t"] + shift) for a, b in zip(self.lines, self.readings[reading])])
        if np.ptp(later[:, 1]) < 0.15:
            return [[0, round(float(np.median(later[:, 1])), 2)]]
        out = []
        for start in np.arange(0, later[-1, 0] + 1, 12):
            some = later[(later[:, 0] >= start) & (later[:, 0] < start + 12)]
            if len(some):
                out.append([round(float(np.median(some[:, 0])), 1), round(float(np.median(some[:, 1])), 2)])
        return out


class Listening:
    """Goes by the words themselves, where the speech model is installed (see
    letters.py), beside the taking in of sound."""

    def __init__(self, readings, model=None, prefer=0, guess=None, usual=None):
        self.hearing = letters.Hearing(readings, model)
        self.able = self.hearing.able
        self.prefer = prefer
        self.guess = guess          # [shift, seconds more a second] of the last time
        self.usual = usual          # how far off the song before was: mostly the player's clock
        self.work = None
        self.got = None
        self.told = False
        self.since = 0.0            # seconds of sound taken in
        self.next = 7.0

    def hear(self, sound, seconds):
        # The two never touch the same: what is being worked on was taken out.
        self.hearing.hear(sound, seconds)
        self.since += len(sound) / RATE

    def look(self, place, other=None):
        """(reading, shift) once it is sure, else None. `other` is how far off the
        lyrics are there by voices.py, which may have it right without being sure."""
        if self.work:
            if self.work.is_alive():
                return None
            self.work = None
            if self.got and self.sure(place, other):
                self.told = True
                self.prefer = self.got[0]
                return self.got[:2]
            return None
        if self.able and self.since >= self.next:
            self.next = self.since + 2.5
            self.work = threading.Thread(target=self.run, daemon=True)
            self.work.start()
        return None

    def run(self):
        try:
            self.got = self.hearing.look(self.prefer)
        except (OSError, ValueError, struct.error):
            # No graphics card it can use, or no memory left on it.
            self.able, self.got = False, None

    def sure(self, place, other=None):
        reading, shift, lead, count, share = self.got
        if self.told:
            return lead > 4
        # Where it was before, or the song before was, it takes less.
        likely = [there for there in (self.usual, other) if there is not None]
        if self.guess:
            likely.append(self.guess[0] + self.guess[1] * place)
        here = shift + self.hearing.readings[reading][self.near(place)]["t"] - self.hearing.readings[0][self.near(place)]["t"]
        if any(abs(here - other) < 0.3 for other in likely):
            return lead > 2 and share > 0.4
        return lead > 5 and share > 0.5

    def near(self, place):
        return min(range(len(self.hearing.readings[0])), key=lambda k: abs(self.hearing.readings[0][k]["t"] - place))

    @property
    def doubts(self):
        """Whether others may say where the lyrics are."""
        return not self.able or not self.told and self.since > 30 and (not self.got or self.got[2] < 1.5)

    @property
    def done(self):
        if not self.told or not self.got:
            return False
        # Lyrics timed word by word don't run away; others are followed for longer.
        timed = any(line.get("words") for line in self.hearing.readings[0])
        return self.got[2] > 10 and self.got[3] >= (12 if timed else 24) or self.since > LAST

    def stop(self):
        if self.work:
            self.work.join(3)
        self.hearing.stop()


def tell(song, points):
    line = [points[0][1], 0]
    if len(points) > 1:
        rate, start = np.polyfit(*np.array(points).T, 1)
        line = [round(float(start), 2), round(float(rate), 5)]
    print(json.dumps({"song": song, "points": points, "line": line}), flush=True)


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
            # Room for some seconds: when it is full, sound is lost and what
            # comes after would be put too early in the song.
            try:
                fcntl.fcntl(self.process.stdout, fcntl.F_SETPIPE_SZ, 1 << 20)
            except (OSError, AttributeError):
                pass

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
    ear = aligner = listener = reader = listening = None
    usual = None            # how far off the last song was
    try:
        model = voices.taught()
    except (OSError, KeyError, ValueError):
        model = None
    song, app, lines, timings, guess = "", "", [], [], None
    points = []             # as last told
    clock = None            # (epoch seconds, position, playing)
    settled, looked = False, 0.0
    paced = 0.0             # when the last frame came, evened out
    told = []               # clear answers so far, as (shift, lines)
    rest = b""
    typed = b""
    stdin = sys.stdin.fileno()
    size = HOP * 8
    dozing = 0.0            # until when the sound is left to gather

    def fresh():
        nonlocal ear, aligner, reader, listening, settled, looked, rest, told
        ear, aligner, settled, looked, rest, told = Ear(), Aligner(lines), False, time.time(), b"", []
        # Which version it goes by doesn't change with the player's clock.
        reader = Reader(lines, timings, model, guess, reader.prefer if reader and reader.lines is lines else 0)
        # The model stays from one to the next, it takes a second to load.
        running, prefer = None, reader.prefer
        if listening:
            if listening.work:
                listening.work.join(3)
            running = listening.hearing.model
            prefer = listening.prefer if listening.hearing.readings[0] is lines else prefer
        listening = Listening(reader.readings, running, prefer, guess, usual)
        if not listening.able:
            listening.stop()

    while True:
        wanted = bool(aligner) and not settled and clock is not None and clock[2] and len(aligner.events) >= 8
        if wanted and not listener:
            listener = Listener(app)
            if not listener.process:
                # Try again later: the stream may not be there yet.
                listener = None
                wanted = False
            ear, rest = Ear(), b""
            if listening.work:
                listening.work.join(3)
            listening.hearing.cut()
        elif listener and not wanted:
            listener.stop()
            listener = None
            if settled:
                listening.stop()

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
                    timings, guess = message.get("timings") or [], message.get("guess")
                    points, clock = [], None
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
            data = os.read(listener.process.stdout.fileno(), 1 << 20)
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
            if count and listening.able and clock and clock[2]:
                listening.hear(sound, clock[1] + paced - 0.025 - clock[0])
            rest = rest[count * size:]

        if listener and time.time() - looked > 2.5:
            looked = time.time()
            place = clock[1] + looked - clock[0] if clock else 0
            read = listening.look(place, reader.near())
            if read is not None:
                found = reader.points(*read)
                if len(found) != len(points) or max(abs(a[1] - b[1]) for a, b in zip(found, points)) > 0.06:
                    points = found
                    tell(song, points)
                usual = min(points, key=lambda point: abs(point[0] - place))[1]
            if listening.done:
                settled = True
            if listening.told:
                continue
            read = reader.look(aligner)
            if not listening.doubts:
                continue
            if read is not None:
                found = reader.points(*read)
                if len(found) != len(points) or max(abs(a[1] - b[1]) for a, b in zip(found, points)) > 0.06:
                    points = found
                    tell(song, points)
                # With this much heard it is final.
                settled = reader.told > LAST
                continue
            # The words have said it; the syllables have nothing to add.
            if reader.told:
                settled = aligner.known.sum() / FPS > 1.5 * LAST
                continue
            found = aligner.shift()
            if found and found[2] and clock and reader.allows(found[0], clock[1]):
                # Told twice, the second time by more lines.
                sure = any(n < found[1] and abs(at - found[0]) < 0.1 for at, n in told)
                told.append((found[0], found[1]))
                if not sure:
                    continue
                if not points or len(points) > 1 or abs(found[0] - points[0][1]) > 0.06:
                    points = [[0, round(found[0], 2)]]
                    tell(song, points)
                elif found[1] >= ENOUGH:
                    settled = True
    if listener:
        listener.stop()
    if listening:
        listening.stop()


if __name__ == "__main__":
    main()
