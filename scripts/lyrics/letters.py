#!/usr/bin/env python3
"""Hears the words of a song with a speech model on the graphics card, for sync.py.

The model (wav2vec2, 66 MB) tells which letter is being said, fifty times a
second. A line of lyrics is where its letters fit, which mostly shows after a few
lines, so this is much quicker than going by sounds as voices.py does. It only
knows the Latin alphabet, and is optional: see install() for what it needs.

Run as a program it is the part that has the model, in the environment made for
it: sound in, letters out. Everything else happens in sync.py, and the model is
gone from memory as soon as the timing is settled.
"""
import json
import os
import re
import struct
import subprocess
import sys
import unicodedata

import numpy as np

HOME = os.path.join(os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share"), "qs-music-player-voice")
PYTHON = os.path.join(HOME, "venv", "bin", "python")
MODEL = os.path.join(HOME, "model_q4f16.onnx")
FPS = 50                    # letters a second
RATE = 16000                # samples a second for the model
GIVEN = 22050               # and as sync.py has them
PIECE, AROUND = 8, 1        # seconds heard at once, and as much more on either side
LETTERS = {c: n for n, c in enumerate("|ETAONIHSRDLUMWCFGYPBVK'XJQZ", 4)}
REACH = 4                   # seconds either way
LAGS = np.arange(-REACH * FPS, REACH * FPS + 1)
BLUR = np.exp(-0.5 * (np.arange(-12, 13) / 4) ** 2)
BLUR /= BLUR.sum()


def there():
    return os.path.exists(PYTHON) and os.path.exists(MODEL)


def spelt(text):
    """The first words of a line as the model's letters, or [] if too few."""
    text = unicodedata.normalize("NFD", text.replace("\u2019", "'")).upper()
    if sum(c.isalpha() and c not in LETTERS for c in text) > 2:
        return []
    text = "".join(c for c in text if unicodedata.category(c) != "Mn")
    words = [re.sub(r"[^A-Z']", "", word) for word in re.split(r"[\s\-]+", text)]
    words = [word for word in words if word.strip("'")][:14]
    if len(words) < 3 or sum(map(len, words)) < 10:
        return []
    return [LETTERS[c] for c in "|".join(words)]


def singer(sound):
    """The middle of the stereo picture, without most of what is to the sides or
    below any voice. On a dense mix the model makes out little otherwise."""
    size, hop = 1024, 256
    count = len(sound)
    padded = np.pad(sound, ((size, size + hop - count % hop), (0, 0)))
    window = np.hanning(size + 1)[:size].astype(np.float32)

    def spectra(x):
        return np.fft.rfft(np.lib.stride_tricks.sliding_window_view(x, size)[::hop] * window, axis=1)

    middle = spectra(padded.mean(1))
    level = np.abs(middle) ** 2
    side = np.abs(spectra((padded[:, 0] - padded[:, 1]) / 2)) ** 2
    share = np.clip((level - 6 * side) / (level + 1e-12), 0.1, 1)
    share[:, np.fft.rfftfreq(size, 1 / GIVEN) < 120] = 0
    frames = np.fft.irfft(middle * share, size, axis=1) * window
    # Four frames overlap everywhere, and their squared windows make 1.5.
    out = np.zeros((len(frames) + 3) * hop, np.float32)
    for k in range(4):
        part = frames[:, k * hop:(k + 1) * hop].reshape(-1)
        out[k * hop:k * hop + len(part)] += part
    return out[size:size + count] / 1.5


def begins(heard, letters):
    """For every frame, how well the letters fit if they begin right there: the
    log of how much likelier the best guess at each frame was."""
    ids = np.array(letters)
    fit = np.maximum(heard - heard.max(1, keepdims=True), -8)
    count = len(ids)
    never = np.full(count, -1e9)
    twice = np.append(ids[1:] == ids[:-1], False)
    # From the end backwards: the best from here on, in a letter and in the gap after it.
    letter, gap = never.copy(), never.copy()
    last = never.copy()
    last[-1] = 0
    out = np.empty(len(fit))
    for t in range(len(fit) - 1, -1, -1):
        following = np.append(letter[1:], -1e9)
        now = fit[t, ids] + np.maximum(np.maximum(letter, np.where(twice, -1e9, following)), np.maximum(gap, last))
        gap = fit[t, 0] + np.maximum(gap, following)
        letter = now
        out[t] = letter[0]
    return out


class Hearing:
    """Finds how far off the lyrics are, by the sound since it was made."""

    def __init__(self, readings, model=None):
        self.readings = readings            # the lines by each version's times
        self.lines = [(k, spelt(line.get("text") or "")) for k, line in enumerate(readings[0])]
        self.lines = [(k, letters) for k, letters in self.lines if letters]
        self.found = {}                     # line: (what it says of the shift, by reading; whether it was heard whole)
        self.model = model
        self.able = len(self.lines) >= 6 and there()
        self.cut()

    def cut(self):
        """What comes next doesn't follow what came before."""
        self.blocks = []                    # as they come
        self.sound = np.zeros((0, 2), np.float32)
        self.starts = []                    # the player's seconds at the first sample, by each block
        self.count = 0
        self.heard = np.zeros((0, 32), np.float32)

    def hear(self, sound, seconds):
        """More stereo sound, which ended at `seconds` in the song."""
        self.blocks.append(sound)
        self.count += len(sound)
        self.starts.append(seconds - self.count / GIVEN)

    def letters(self):
        """Has the model hear what it hasn't, up to now."""
        if not self.starts:
            return
        blocks, self.blocks = self.blocks, []
        self.sound = np.concatenate([self.sound] + blocks)
        # The sound itself is even, only the telling of when it came isn't: that
        # can be late, on a busy computer, but not early.
        self.start = float(np.percentile(self.starts, 10))
        if not self.model:
            self.model = subprocess.Popen([PYTHON, os.path.abspath(__file__)], stdin=subprocess.PIPE,
                                          stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        samples = GIVEN // FPS
        total = len(self.sound) // samples
        # The last second lacked what comes after it.
        first = max(0, len(self.heard) - AROUND * FPS)
        kept = [self.heard[:first]]
        length = PIECE + 2 * AROUND
        while first < total:
            begin = max(0, first - AROUND * FPS)
            end = min(total, first + PIECE * FPS)
            some = self.sound[begin * samples:begin * samples + length * GIVEN]
            whole = np.fft.rfft(np.pad(singer(some), (0, length * GIVEN - len(some))))
            whole = np.fft.irfft(whole[:length * RATE // 2 + 1], length * RATE).astype("<f4")
            self.model.stdin.write(whole.tobytes())
            self.model.stdin.flush()
            size = self.model.stdout.read(4)
            if len(size) < 4:
                raise OSError("the model ended")
            got = np.frombuffer(self.model.stdout.read(struct.unpack("<i", size)[0] * 128), "<f4").reshape(-1, 32)
            kept.append(got[first - begin:end - begin])
            first = end
        self.heard = np.concatenate(kept)

    def weigh(self):
        """What every line heard says of the shift."""
        now = self.start + len(self.heard) / FPS
        for k, letters in self.lines:
            times = [reading[k]["t"] for reading in self.readings]
            long = min(6.0, 1 + 0.12 * len(letters))
            if self.found.get(k, (0, False))[1] or min(times) - 1 < self.start or max(times) + long + 1 > now:
                continue
            first = int(round((min(times) - self.start) * FPS)) - REACH * FPS
            last = int(round((max(times) - self.start) * FPS)) + REACH * FPS
            a, b = max(0, first), min(len(self.heard), last + 1 + int(long * FPS))
            fits = begins(self.heard[a:b], letters)
            # Beginnings with too little heard after them are not known.
            fits = fits[:max(1, min(last + 1, len(self.heard) - int(long * 0.6 * FPS)) - a)]
            whole = len(fits) == last + 1 - first
            rows = []
            for t in times:
                at = int(round((t - self.start) * FPS)) + LAGS - a
                known = (at >= 0) & (at < len(fits))
                if not known.any():
                    rows.append(np.zeros(len(LAGS)))
                    continue
                chance = np.where(known, np.exp((fits[np.clip(at, 0, len(fits) - 1)] - fits[at[known]].max()) / 2), 0)
                chance = np.convolve(chance / chance.sum() * known.mean(), BLUR, "same")
                # A line may be sung unlike it is written, or not be made out.
                rows.append(np.log(0.5 + 0.5 * np.where(known, chance * len(LAGS), 1)))
            self.found[k] = rows, whole

    def answer(self, prefer=0):
        """(reading, shift, how much likelier than any other place, lines, the
        share of them that are there) or None."""
        if len(self.found) < 2:
            return None
        lines = sorted(self.found)
        total = np.sum([self.found[k][0] for k in lines], 0)
        total = total - 0.5 * (np.arange(len(total)) != prefer)[:, None] - np.maximum(0, np.abs(LAGS) / FPS - 1.5)
        away = np.array([np.median([reading[k]["t"] - self.readings[0][k]["t"] for k in lines]) for reading in self.readings])
        where = away[:, None] + LAGS / FPS
        which, lag = np.unravel_index(total.argmax(), total.shape)
        if lag in (0, len(LAGS) - 1):
            return None
        lead = float(total[which, lag] - total[np.abs(where - where[which, lag]) > 0.3].max())
        # If the lyrics run away from the song, the latest lines know best.
        if len(lines) > 12:
            late = np.sum([self.found[k][0][which] for k in lines[-8:]], 0)
            near = np.abs(LAGS - LAGS[lag]) <= FPS
            peak = int(np.where(near, late, -np.inf).argmax())
            if late[peak] - late[np.abs(LAGS - LAGS[peak]) > 0.3 * FPS].max() > 4:
                lag = peak
        share = np.mean([self.found[k][0][which][max(0, lag - 10):lag + 11].max() > 0.5 for k in lines])
        return int(which), float(LAGS[lag] / FPS), lead, len(lines), float(share)

    def look(self, prefer=0):
        self.letters()
        if len(self.heard):
            self.weigh()
        return self.answer(prefer)

    def stop(self):
        if self.model:
            self.model.kill()
            self.model.wait()
            self.model = None


def install():
    """What it takes: a Python with onnxruntime-webgpu, which runs on any card
    with Vulkan, and the model. 150 MB in all."""
    source = "https://huggingface.co/Xenova/wav2vec2-base-960h/resolve/main/onnx/model_q4f16.onnx"
    os.makedirs(HOME, exist_ok=True)
    subprocess.run(["uv", "venv", "--allow-existing", "--python", "3.12", os.path.join(HOME, "venv")], check=True)
    subprocess.run(["uv", "pip", "install", "--python", PYTHON, "onnxruntime-webgpu==1.27.0", "numpy"], check=True)
    if not os.path.exists(MODEL):
        subprocess.run(["curl", "-fL", "-o", MODEL + ".part", source], check=True)
        os.rename(MODEL + ".part", MODEL)


def serve():
    import onnxruntime
    # Nothing else may be written among the answers.
    out = os.fdopen(os.dup(1), "wb")
    os.dup2(2, 1)
    options = onnxruntime.SessionOptions()
    options.log_severity_level = 4
    # Not on the processor: there it would cost more than it is worth.
    model = onnxruntime.InferenceSession(MODEL, options, providers=["WebGpuExecutionProvider"])
    size = (PIECE + 2 * AROUND) * RATE * 4
    while True:
        data = sys.stdin.buffer.read(size)
        if len(data) < size:
            return
        # A little more, or the last frame is missing.
        sound = np.pad(np.frombuffer(data, "<f4"), (0, 80))
        sound = (sound - sound.mean()) / (sound.std() + 1e-5)
        said = model.run(None, {"input_values": sound[None].astype(np.float32)})[0][0].astype("<f4")
        out.write(struct.pack("<i", len(said)) + said.tobytes())
        out.flush()


if __name__ == "__main__":
    install() if sys.argv[1:] == ["install"] else serve()
