#!/usr/bin/env python3
"""Fetch synchronized lyrics.

Providers are tried in order of how well they sync, then how well they cover:

1. AMLL TTML DB  - word-level timing, keyed straight off the Spotify track id,
                   so there is no fuzzy matching to get wrong. Community built,
                   so it does not have everything.
2. LRCLIB        - line-level, matched on title/artist/album/duration.
3. NetEase       - line-level, catches tracks LRCLIB is missing.

The last two are searched, so what they return has to be checked: see Song for
what counts as the same song, and rank_of() for which recording of it.
"""

from __future__ import annotations

import difflib
import json
import os
import re
import sys
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from concurrent.futures import ThreadPoolExecutor
from difflib import SequenceMatcher

API = "https://lrclib.net/api"
AMLL = "https://raw.githubusercontent.com/amll-dev/amll-ttml-db/main/spotify-lyrics"
NETEASE = "https://music.163.com/api"
NE_HEADERS = {"User-Agent": "Mozilla/5.0", "Referer": "https://music.163.com"}
# LRCLIB answers in ~1.5s and AMLL in ~0.1s; anything past a few seconds is a
# stalled connection, and waiting 12s on each one let a single stall cost a minute.
TIMEOUT = 6
# How long a better provider may keep a finished fallback's answer waiting.
FALLBACK_GRACE = 2.5
REQUEST_DELAY = 0.25
LRCMUX = "https://api.lrcmux.dev"
USER_AGENT = "QS-Music-Player/1.1 (https://github.com/zonicisalive/quickshell-music-player/)"

STAMP = re.compile(r"\[(\d{1,3}):(\d{2}(?:[.:]\d{1,3})?)\]")
# Enhanced LRC times every word as well: <00:12.34>word
WORD_STAMP = re.compile(r"<(\d{1,3}):(\d{2}(?:[.:]\d{1,3})?)>")
OFFSET = re.compile(r"^\s*\[offset:\s*([+-]?\d+)\s*\]", re.IGNORECASE | re.MULTILINE)
# TTML clock values: 12.5s, 01:02.345 or 01:02:03.456
CLOCK = re.compile(r"^(?:(\d+):)?(?:(\d+):)?(\d+(?:\.\d+)?)s?$")
SPOTIFY_ID = re.compile(r"^[A-Za-z0-9]{22}$")

q = urllib.parse.quote


def emit(payload: dict, request_id: str = "") -> None:
    if request_id:
        payload["requestId"] = request_id
    sys.stdout.write(json.dumps(payload, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def get_json(url: str):
    return get_json_with(url, {"User-Agent": USER_AGENT})


def get_json_with(url: str, headers: dict):
    request = urllib.request.Request(url, headers=headers)
    try:
        response = urllib.request.urlopen(request, timeout=TIMEOUT)
    except urllib.error.HTTPError as exc:
        if exc.code != 429:
            raise
        # The shell asks again later by itself; don't hold the others up for long.
        wait = exc.headers.get("Retry-After") or "1"
        if not wait.isdigit() or int(wait) > 3:
            raise
        time.sleep(int(wait))
        response = urllib.request.urlopen(request, timeout=TIMEOUT)
    with response:
        return json.loads(response.read().decode("utf-8", "replace"))


def clock(minutes: str, seconds: str) -> float:
    return int(minutes) * 60 + float(seconds.replace(":", "."))


def timed_words(raw: str) -> list:
    """The words of an enhanced LRC line, in the shape parse_ttml() gives."""
    marks = list(WORD_STAMP.finditer(raw))
    words = []
    for i, mark in enumerate(marks):
        begin = clock(*mark.groups())
        last = i + 1 == len(marks)
        piece = raw[mark.end():len(raw) if last else marks[i + 1].start()]
        if not piece.strip():
            continue
        end = begin + 0.4 if last else clock(*marks[i + 1].groups())
        words.append({"t": round(begin, 3), "d": round(max(0.05, end - begin), 3),
                      "text": piece.strip(), "sp": last or piece[-1:].isspace()})
    return words


def parse_lrc(lrc: str) -> list:
    out = []
    # In thousandths; more than nothing means everything comes sooner.
    offset = OFFSET.search(lrc)
    early = int(offset.group(1)) / 1000 if offset else 0.0
    for raw in lrc.splitlines():
        stamps = list(STAMP.finditer(raw))
        if not stamps:
            continue
        rest = raw[stamps[-1].end():]
        text = re.sub(r"\s+", " ", WORD_STAMP.sub("", rest)).strip()
        words = timed_words(rest) if len(stamps) == 1 else []
        for word in words:
            word["t"] = round(max(0.0, word["t"] - early), 3)
        for stamp in stamps:
            line = {"t": round(max(0.0, clock(*stamp.groups()) - early), 3), "text": text}
            if words:
                line["words"] = words
            out.append(line)
    out.sort(key=lambda line: line["t"])
    return out


# ── Is it the same song? ────────────────────────────────────────────────────

# What tells recordings of a song apart. Only looked for in brackets or after a
# dash, so "Live Your Life" is not a concert.
VERSIONS = {
    "live": r"\blive\b(?=\W*(?:$|\d|(?:at|in|from|on|version|session|performance|acoustic|recording|"
            r"edit|remaster(?:ed)?|video|audio)\b))|\bunplugged\b|\bconcert\b|\bsessions?\b",
    "acoustic": r"\bacoustic\b|\bstripped\b|\bpiano version\b",
    "remix": r"\bremix(ed)?\b|\bmashup\b|\bbootleg\b|\brework\b",
    "fast": r"\bsped[ -]?up\b|\bspeed up\b|\bnightcore\b",
    "slow": r"\bslowed\b",
    "instrumental": r"\binstrumental\b|\bkaraoke\b",
    "demo": r"\bdemo\b",
    "cover": r"\bcover\b",
    "extended": r"\bextended\b",
    "again": r"\btaylor'?s version\b|\bre-?recorded\b",
}
VERSIONS = {name: re.compile(rule) for name, rule in VERSIONS.items()}
# Notes that say nothing about which song it is.
NOTE = re.compile(
    r"\b(feat|ft|featuring|with|prod|from|remaster(ed)?|mono|stereo|explicit|clean|edit|version|"
    r"mix|deluxe|bonus|official|video|audio|lyrics?|visuali[sz]er|hd|hq|4k|mv|ost|soundtrack|"
    r"single|album|original|anniversary|edition|interlude|intro|outro|skit)\b")
GUEST = re.compile(r"\s+[(\[]?\b(feat|ft|featuring)\b\.?\s.*$", re.IGNORECASE)
BRACKET = re.compile(r"[(\[（【［]([^()\[\]（）【】［］]*)[)\]）】］]")
DASH = re.compile(r"\s+[-–—|]\s+")


def plain(value: str) -> str:
    """Lower case, without accents, and with one kind of apostrophe."""
    value = unicodedata.normalize("NFKD", value or "")
    value = re.sub("[\u0300-\u036f]", "", value)
    value = unicodedata.normalize("NFC", value).casefold()
    return re.sub("[\u2018\u2019\u00b4`]", "'", value).replace("&", " and ").replace("$", "s").strip()


def squash(value: str) -> str:
    """Only the letters and digits, so spacing and punctuation don't count."""
    value = plain(value)
    kept = "".join(c for c in value if unicodedata.category(c)[0] in "LNM")
    # A name made of signs alone ("+", "...") is all it has.
    return kept or re.sub(r"\s", "", value)


def scripts(value: str) -> set:
    return {unicodedata.name(c, "?").split()[0] for c in value if c.isalpha()}


def alike(a: str, b: str) -> bool:
    """The same squashed name, give or take a slip in a long one."""
    if not a or not b:
        return False
    if a == b:
        return True
    if min(len(a), len(b)) < 8 or re.sub(r"\D", "", a) != re.sub(r"\D", "", b):
        return False
    return SequenceMatcher(None, a, b).ratio() >= 0.9


def artist_names(artist: str) -> list:
    """Every name in a credit, the whole of it first."""
    artist = re.sub(r"\s+-\s+topic$|\s*vevo$", "", artist.strip(), flags=re.IGNORECASE)
    parts = re.split(r"\s*[,;/&+、，]\s*|\s+(?:feat\.?|ft\.?|featuring|and|with|x|vs\.?)\s+", artist, flags=re.IGNORECASE)
    out = []
    for name in [artist] + parts:
        name = squash(re.sub(r"^the\s+", "", name.strip(), flags=re.IGNORECASE))
        if name and name not in out:
            out.append(name)
    return out


class Song:
    """A title taken apart: what it is called, and which recording it is."""

    def __init__(self, title: str, artist: str):
        self.artists = artist_names(artist)
        # Ripped files: "05 - Song".
        title = re.sub(r"^(?:0\d\s+|\d{1,2}\s*[-.]\s+)(?=\S)", "", title.strip())
        # Video titles: "Artist - Song (Official Video)".
        sides = DASH.split(title, maxsplit=1)
        if len(sides) == 2:
            who = GUEST.sub("", BRACKET.sub(" ", sides[0])).strip()
            # Not "Black Sabbath - 2009 Remaster", a song called like its band.
            note = plain(BRACKET.sub(" ", sides[1]))
            only_note = any(rule.search(note) for rule in VERSIONS.values()) or not re.sub(r"[\W\d]", "", NOTE.sub("", note))
            if set(artist_names(who)) & set(self.artists) and not only_note:
                title = sides[1]
        title = title.strip()
        self.versions = set()
        names = []

        def note(text: str) -> bool:
            """Whether an aside is about the recording, not part of the name."""
            low = plain(text)
            found = {name for name, rule in VERSIONS.items() if rule.search(low)}
            self.versions |= found
            return bool(found) or bool(NOTE.search(low)) or bool(re.fullmatch(r"\W*\d{4}\W*", low))

        asides = [aside for aside in BRACKET.findall(title) if not note(aside)]
        bare = BRACKET.sub(" ", title).strip()
        # A name can be nothing but a bracket.
        bare = GUEST.sub("", bare).strip() or title
        parts = DASH.split(bare)
        while len(parts) > 1 and note(parts[-1]):
            parts.pop()
        # What to search for: the name without its notes.
        self.title = " - ".join(parts).strip()
        whole = " ".join([self.title] + asides)
        for name in [self.title, whole, parts[0]] + asides + re.split(r"\s*[/;\x00\x1f]\s*", self.title):
            name = squash(name)
            if name and name not in names:
                names.append(name)
        # The first two are the song's name; the others only might be.
        self.main = {squash(self.title), squash(whole)}
        self.names = names
        # "Ni**as": the stars stand for letters.
        self.censored = None
        if re.search(r"\w\*+|\*+\w", self.title):
            rule = "".join("." if c == "*" else re.escape(c) for c in re.sub(r"[^\w*]", "", plain(self.title)))
            self.censored = re.compile(rule + r"\Z")

    def same_title(self, other: "Song") -> bool:
        for mine, theirs in ((self.main, other.names), (other.main, self.names)):
            if any(alike(a, b) for a in mine for b in theirs):
                return True
        return any(a.censored and any(a.censored.match(name) for name in b.main)
                   for a, b in ((self, other), (other, self)))

    def same_artist(self, other: "Song") -> bool:
        return any(alike(a, b) for a in self.artists for b in other.artists)

    def foreign_artist(self, other: "Song") -> bool:
        """The credit is in another script, so the names can't be compared."""
        mine, theirs = scripts("".join(self.artists)), scripts("".join(other.artists))
        return bool(mine and theirs) and not mine & theirs


# How well an answer fits: the right recording, probably, or only if there is
# nothing better. None is not at all.
RIGHT, LIKELY, DOUBTFUL = 0, 1, 2


def rank_of(wanted: Song, got: Song, duration, length):
    if not wanted.same_title(got):
        return None
    gap = abs(length - duration) if duration and length else None
    if not wanted.same_artist(got):
        # Then only the length can vouch for it.
        if gap is None or gap > 2 or not wanted.foreign_artist(got):
            return None
        return LIKELY
    same = wanted.versions == got.versions
    if gap is None:
        return RIGHT if same and not duration else DOUBTFUL
    # Lyrics written for another length run out of step with the song.
    if gap <= 4:
        return RIGHT if same else LIKELY
    if gap <= 10:
        return LIKELY if same else DOUBTFUL
    if same and gap <= min(20, duration * 0.1):
        return DOUBTFUL
    return None


def first_line_time(lines: list):
    for line in lines:
        if line.get("text", "").strip():
            return line["t"]
    return None


def in_step(a: list, b: list) -> bool:
    """Whether two uploads put their lines at the same times. The words are not
    compared: they may be spelt or translated differently."""
    few, many = sorted(([line["t"] for line in lines if line.get("text", "").strip()]
                        for lines in (a, b)), key=len)
    if not few:
        return False
    met, at = 0, 0
    for t in few:
        while at + 1 < len(many) and abs(many[at + 1] - t) <= abs(many[at] - t):
            at += 1
        met += abs(many[at] - t) <= 0.4
    return met >= 0.6 * len(few)


def words_of(lines: list) -> list:
    """[(word, seconds of its line, whether it opens the line)]"""
    return [(word, line["t"], n == 0) for line in lines
            for n, word in enumerate(re.findall(r"[^\W_]+", line["text"].lower().replace("'", "")))]


def retimed(lines: list, other: list):
    """When each of `lines` comes by the times of another version, whose lines may
    be broken elsewhere; None if they aren't the same words."""
    ours, theirs = words_of(lines), words_of(other)
    known = []
    matcher = difflib.SequenceMatcher(None, [w[0] for w in ours], [w[0] for w in theirs], autojunk=False)
    blocks = matcher.get_matching_blocks()
    if sum(block.size for block in blocks) < 0.8 * max(1, len(ours)):
        return None
    for block in blocks:
        for k in range(block.size):
            (_, at, opens), (_, there, opened) = ours[block.a + k], theirs[block.b + k]
            if opens and opened and (not known or at > known[-1][0]):
                known.append((at, there - at))
    if len(known) < 10:
        return None
    # A line that is off by itself says nothing of the rest.
    known = [(at, sorted(d for _, d in known[max(0, k - 2):k + 3])[len(known[max(0, k - 2):k + 3]) // 2])
             for k, (at, _) in enumerate(known)]
    out, k = [], 0
    for line in lines:
        while k + 1 < len(known) and known[k + 1][0] <= line["t"]:
            k += 1
        (a, da), (b, db) = known[k], known[min(k + 1, len(known) - 1)]
        share = min(1.0, max(0.0, (line["t"] - a) / (b - a))) if b > a else 0.0
        out.append(round(line["t"] + da + (db - da) * share, 2))
    return out


def other_timings(lines: list, candidates: list, most: int = 4) -> list:
    """The ways other versions time these lines, where they run away from this one
    or from each other: made for another release, or stretched. Which is right
    only the song can tell, see sync.py. A version that is off by the same all
    along is no other timing, only a shift. The commonest come first."""
    found = []      # [times, how many have them]
    for other, _ in candidates:
        if other is lines:
            continue
        times = retimed(lines, other)
        if times is None:
            continue
        for kept in [[[line["t"] for line in lines], 0]] + found:
            apart = sorted(a - b for a, b in zip(times, kept[0]))
            if apart[-1 - len(apart) // 20] - apart[len(apart) // 20] < 0.35:
                kept[1] += 1
                break
        else:
            found.append([times, 1])
    found.sort(key=lambda item: -item[1])
    return [times for times, _ in found[:most]]


# Other ways to time the lines a provider gave, by its name.
TIMINGS = {}


def pick_by_consensus(candidates: list, duration) -> list:
    """The parsed lines most uploads agree on.

    LRCLIB holds many uploads of a popular song and a few are synced to a
    different master or just mistimed (Reminder has six uploads twelve seconds
    late, one of them the exact album match). The upload whose lines are in step
    with the most others wins, and among equals the one whose length is closest
    to the track's.
    """
    usable = [(lines, length) for lines, length in candidates if first_line_time(lines) is not None]
    if not usable:
        return []
    friends = [sum(in_step(lines, other) for other, _ in usable) for lines, _ in usable]
    group = [upload for upload, count in zip(usable, friends) if count >= 0.75 * max(friends)]

    def sung(lines: list) -> list:
        return [line["t"] for line in lines if line.get("text", "").strip()]

    # Some leave lines out, so the usual number of them is the better sign.
    usual = sorted(len(sung(lines)) for lines, _ in group)[len(group) // 2]

    def score(upload: tuple) -> tuple:
        lines, length = upload
        gap = abs(length - float(duration)) if duration and length else 0.0
        # Lines after the end are for something longer.
        over = bool(duration) and sung(lines)[-1] > float(duration) + 3
        return over, gap > 2, abs(len(sung(lines)) - usual), gap

    return min(group, key=score)[0]


def find_lyrics(title: str, artist: str, album: str, duration) -> tuple:
    """The best lines LRCLIB has and how well they fit, or ([], None)."""
    wanted = Song(title, artist)
    lead = artist.strip()
    leads = re.split(r"\s*[,;]\s*", re.sub(r"\s+-\s+topic$|\s*vevo$", "", lead, flags=re.IGNORECASE))

    def search(name: str, by: str) -> str:
        return "%s/search?track_name=%s&artist_name=%s" % (API, q(name), q(by))

    exact = []
    if album and duration:
        exact.append(
            "%s/get?track_name=%s&artist_name=%s&album_name=%s&duration=%d"
            % (API, q(title), q(artist), q(album), int(duration))
        )
    # As the player has it, and by the bare name with only the first artist:
    # uploads seldom carry the same notes and guests. A search gives at most
    # twenty, so both are worth asking.
    exact.append(search(title, lead))
    if (wanted.title, leads[0]) != (title, lead):
        exact.append(search(wanted.title, leads[0]))
    # The free-text searches are only for when those found nothing that fits.
    broad = ["%s/search?q=%s" % (API, q("%s %s" % (wanted.title, name))) for name in leads[:2]]

    had_response = False
    last_error = None
    ranked = {RIGHT: [], LIKELY: [], DOUBTFUL: []}
    seen = set()

    def take(payload) -> None:
        for candidate in payload if isinstance(payload, list) else [payload]:
            if not isinstance(candidate, dict) or candidate.get("id") in seen:
                continue
            seen.add(candidate.get("id"))
            if not candidate.get("syncedLyrics"):
                continue
            length = float(candidate.get("duration") or 0)
            got = Song(candidate.get("trackName") or "", candidate.get("artistName") or "")
            rank = rank_of(wanted, got, duration, length)
            if rank is None:
                continue
            lines = parse_lrc(candidate["syncedLyrics"])
            if first_line_time(lines) is not None:
                ranked[rank].append((lines, length))

    def ask(urls: list) -> None:
        nonlocal had_response, last_error
        # They go out together; the vote needs all of them anyway.
        with ThreadPoolExecutor(max_workers=len(urls)) as pool:
            for future in [pool.submit(get_json, url) for url in urls]:
                try:
                    take(future.result())
                    had_response = True
                except urllib.error.HTTPError as exc:
                    # "/get" has no such song, which is an answer.
                    if exc.code == 404:
                        had_response = True
                    else:
                        last_error = exc
                except (urllib.error.URLError, ValueError, OSError) as exc:
                    last_error = exc

    ask(exact)
    if not ranked[RIGHT] and not ranked[LIKELY]:
        time.sleep(REQUEST_DELAY)
        ask(broad)

    for rank in (RIGHT, LIKELY, DOUBTFUL):
        if ranked[rank]:
            lines = pick_by_consensus(ranked[rank], duration)
            TIMINGS["lrclib"] = other_timings(lines, ranked[rank])
            return lines, rank
    if not had_response and last_error is not None:
        raise last_error
    return [], None


def get_text(url: str, headers: dict = None, timeout: float = TIMEOUT) -> str:
    request = urllib.request.Request(url, headers=headers or {"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=timeout) as response:
        return response.read().decode("utf-8", "replace")


def ttml_seconds(value: str):
    match = CLOCK.match((value or "").strip())
    if not match:
        return None
    first, second, rest = match.groups()
    parts = [p for p in (first, second) if p is not None]
    total = float(rest)
    for depth, part in enumerate(reversed(parts)):
        total += int(part) * (60 ** (depth + 1))
    return round(total, 3)


def local_name(tag: str) -> str:
    return tag.rsplit("}", 1)[-1]


def span_role(node) -> str:
    for key, value in node.attrib.items():
        if local_name(key) == "role":
            return value
    return ""


def leaf_spans(node, out: list) -> None:
    """Word spans in document order. Background vocals, translations and
    romanisations carry their own timing but would double up the line."""
    def gap(between: str) -> None:
        # A space after something left out still parts the words around it.
        if out and any(ch.isspace() for ch in between):
            out[-1]["tail"] += " "

    for child in node:
        if local_name(child.tag) != "span":
            continue
        if span_role(child) in ("x-bg", "x-translation", "x-roman"):
            gap(child.tail or "")
            continue
        if any(local_name(inner.tag) == "span" for inner in child):
            leaf_spans(child, out)
            gap(child.tail or "")
            continue
        if not (child.text or "").strip():
            gap((child.text or "") + (child.tail or ""))
            continue
        out.append({
            "begin": ttml_seconds(child.attrib.get("begin", "")),
            "end": ttml_seconds(child.attrib.get("end", "")),
            "text": child.text,
            "tail": child.tail or "",
        })


def span_words(span: dict) -> list:
    """The words of one timed span. Usually it is a word or a syllable, with the
    space after it outside; some files put the space inside, non-breaking or
    not, or time a few words together, which then share the time by length."""
    text = span["text"].replace("\u200b", "").replace("\ufeff", "")
    parts = text.split()
    if not parts:
        return []
    end = span["end"] if span["end"] is not None else span["begin"]
    whole = max(0.0, end - span["begin"])
    total = sum(len(part) for part in parts)
    words, done = [], 0
    for part in parts:
        words.append({
            "t": round(span["begin"] + whole * done / total, 3),
            "d": round(whole * len(part) / total, 3),
            "text": part,
            "sp": True,
        })
        done += len(part)
    # A syllable: "cup"+"boards" have no space between them while "wait" does.
    # Carried as a flag the renderer can group and wrap on.
    words[-1]["sp"] = text[-1:].isspace() or span["tail"][:1].isspace()
    return words


def parse_ttml(raw: str) -> list:
    root = ET.fromstring(raw)
    lines = []
    for node in root.iter():
        if local_name(node.tag) != "p":
            continue
        start = ttml_seconds(node.attrib.get("begin", ""))
        if start is None:
            continue

        spans = []
        leaf_spans(node, spans)
        words = []
        for span in spans:
            if span["begin"] is None:
                continue
            if words and span["text"][:1].isspace():
                words[-1]["sp"] = True
            words += span_words(span)
        text = "".join(word["text"] + (" " if word["sp"] else "") for word in words)

        text = text.strip()
        if text and words:
            lines.append({"t": start, "text": text, "words": words})
            continue

        # A line with no usable word spans still carries its own timing.
        plain = " ".join("".join(node.itertext()).split())
        if plain:
            lines.append({"t": start, "text": plain})

    lines.sort(key=lambda line: line["t"])
    return lines


def fetch_amll(spotify_id: str) -> list:
    """Word-level lyrics addressed by Spotify track id, so nothing is matched
    by guesswork; the id either has an entry or it does not."""
    if not spotify_id or not SPOTIFY_ID.match(spotify_id):
        return []
    try:
        # A static file on a CDN answers in ~0.1s. It is also first in line, so
        # an occasional stall here would hold back the providers behind it.
        return parse_ttml(get_text("%s/%s.ttml" % (AMLL, spotify_id), timeout=2.5))
    except urllib.error.HTTPError as exc:
        if exc.code == 404:
            return []
        raise
    except (ET.ParseError, TimeoutError, urllib.error.URLError):
        # A stalled or unreachable CDN is a miss for this provider, not an error
        # for the whole lookup — the line-level providers still get their say.
        return []


def fetch_lrcmux(title: str, artist: str, album: str, duration) -> tuple:
    """As find_lyrics(). Asks Deezer, KuGou and YouTube Music for us, mostly with
    every word timed."""
    wanted = Song(title, artist)
    asked = {"artist": artist, "title": title, "level": "word", "format": "json"}
    if album:
        asked["album"] = album
    if duration:
        asked["duration"] = str(int(duration))
    try:
        payload = json.loads(get_text("%s/get?%s" % (LRCMUX, urllib.parse.urlencode(asked)), timeout=5))
    except urllib.error.HTTPError as exc:
        if exc.code == 404:
            return [], None
        raise
    track, meta = payload.get("track") or {}, payload.get("meta") or {}
    rank = rank_of(wanted, Song(track.get("title") or "", track.get("artist") or ""), duration, track.get("duration") or 0)
    if rank is None or meta.get("level") not in ("word", "line"):
        return [], None
    lines = []
    for line in payload.get("lines") or []:
        start = (line.get("start") or 0) / 1000
        entry = {"t": round(start, 3), "text": (line.get("text") or "").strip()}
        words = []
        for word in line.get("words") or []:
            text = word.get("text") or ""
            # Spaces come after a word, before one, or by themselves.
            if words and (not text.strip() or text[:1].isspace()):
                words[-1]["sp"] = True
            if text.strip():
                words.append({"t": round(word["start"] / 1000, 3), "d": round(max(0, word["end"] - word["start"]) / 1000, 3),
                              "text": text.strip(), "sp": text[-1:].isspace()})
        if words:
            words[-1]["sp"] = True
            entry["words"] = words
        lines.append(entry)
    lines = drop_credits(lines, wanted)
    if sum(bool(line["text"]) for line in lines) <= 2:
        return [], None
    # Lines alone are had elsewhere, from more people.
    return lines, rank if any(line.get("words") for line in lines) else max(rank, LIKELY)


# NetEase prefixes its LRC with timed credit lines — "作词 : …" (lyricist),
# "作曲 : …" (composer), "编曲 : …", "Producer : …" — which otherwise play as
# if they were sung. Match the known roles only, so a real lyric with a colon
# ("Listen: …") is never dropped.
CREDIT = re.compile(
    r"^\s*(作词|作曲|编曲|制作人|制作|监制|混音|母带|录音|和声|和音|吉他|贝斯|鼓|键盘|弦乐|"
    r"出品|发行|策划|统筹|企划|OP|SP|词|曲|"
    r"lyricist|lyrics?|composer|composed by|written by|(?:co-?)?writers?|producers?|produced by|"
    r"artists?|singer|song|title|album|co-?producers?|sample[sd]?|"
    r"arranger|arranged by|mix(ing)?( engineer)?|master(ing)?( engineer)?|recording|"
    r"vocal( producer)?|guitar|bass|drums|keyboards?|strings|publisher|label)"
    r"\s*(by)?\s*[:：]", re.IGNORECASE)


# A heading rather than something sung: "[Verse 2]", "(Part I)".
HEADING = re.compile(r"^\s*(?:[\[［【].*[\]］】]|\(part\s+\w+\))\s*$", re.IGNORECASE)


def drop_credits(lines: list, song: Song = None) -> list:
    kept = [line for line in lines if not CREDIT.match(line.get("text", ""))
            and not HEADING.match(line.get("text", ""))]
    # Many open with the song's own name: "Dynamite - BTS (防弹少年团)".
    if song and kept and DASH.search(kept[0].get("text", "")):
        name, by = DASH.split(kept[0]["text"], maxsplit=1)
        if song.same_title(Song(name, "")) and set(artist_names(BRACKET.sub(" ", by))) & set(song.artists):
            kept = kept[1:]
    return kept


def fetch_netease(title: str, artist: str, duration) -> tuple:
    """As find_lyrics()."""
    wanted = Song(title, artist)
    lead = re.split(r"\s*[,;]\s*", re.sub(r"\s+-\s+topic$|\s*vevo$", "", artist.strip(), flags=re.IGNORECASE))[0]
    found = get_json_with("%s/search/get?s=%s&type=1&limit=10"
                          % (NETEASE, q("%s %s" % (wanted.title, lead))), NE_HEADERS)
    songs = ((found or {}).get("result") or {}).get("songs") or []

    matches = []
    for song in songs:
        names = ", ".join(a.get("name") or "" for a in song.get("artists") or [])
        length = (song.get("duration") or 0) / 1000.0
        rank = rank_of(wanted, Song(song.get("name") or "", names), duration, length)
        if rank is not None:
            matches.append((rank, abs(length - duration) if duration and length else 0.0, song))

    matches.sort(key=lambda match: match[:2])
    for rank, _, song in matches[:4]:
        payload = get_json_with("%s/song/lyric?id=%s&lv=1&kv=1&tv=-1"
                                % (NETEASE, song.get("id")), NE_HEADERS)
        lines = drop_credits(parse_lrc(((payload or {}).get("lrc") or {}).get("lyric") or ""), wanted)
        # One line is a notice ("instrumental, please enjoy"), not lyrics.
        if sum(bool(line["text"]) for line in lines) > 2:
            return lines, rank
    return [], None


def main() -> None:
    args = sys.argv[1:]
    title = args[0].strip() if len(args) > 0 else ""
    artist = args[1].strip() if len(args) > 1 else ""
    album = args[2].strip() if len(args) > 2 else ""
    request_id = args[4].strip() if len(args) > 4 else ""
    spotify_id = args[5].strip() if len(args) > 5 else ""

    # Some players put it all in the title: "Artist - Song".
    if title and not artist:
        sides = DASH.split(title, maxsplit=1)
        if len(sides) == 2:
            artist, title = (side.strip() for side in sides)
    if not title or not artist:
        emit({"status": "no_info"}, request_id)
        return

    try:
        duration = float(args[3]) if len(args) > 3 and args[3] else None
    except ValueError:
        duration = None

    # Word-level first, then the two line-level sources for coverage. All
    # are asked at once and the answers read back in priority order, so a slow
    # or dead provider only costs its own timeout instead of delaying the ones
    # behind it, and one failing never stops the others being heard.
    providers = (
        ("amll", lambda: (fetch_amll(spotify_id), RIGHT)),
        ("lrcmux", lambda: fetch_lrcmux(title, artist, album, duration)),
        ("lrclib", lambda: find_lyrics(title, artist, album, duration)),
        ("netease", lambda: fetch_netease(title, artist, duration)),
    )

    pool = ThreadPoolExecutor(max_workers=len(providers))
    pending = [(name, pool.submit(provider)) for name, provider in providers]

    def answer(name: str, lines: list) -> None:
        emit({
            "status": "ok",
            "source": name,
            "worded": any(line.get("words") for line in lines),
            "lines": lines,
            "timings": TIMINGS.get(name, []),
        }, request_id)
        # The shell reads the answer when this process exits; don't linger on
        # lower-priority lookups nobody needs any more.
        os._exit(0)

    results = {}
    last_error = None
    fallback_since = None
    while True:
        for name, future in pending:
            if name in results or not future.done():
                continue
            try:
                results[name] = future.result()
            except Exception as exc:
                last_error = exc
                results[name] = ([], None)

        # Walk in priority order: stop at the first provider still thinking,
        # take the first one that has the right recording.
        for name, _ in pending:
            if name not in results:
                break
            if results[name][0] and results[name][1] == RIGHT:
                answer(name, results[name][0])

        # What there is, the best fit first and then by priority.
        have = [name for name, _ in pending if name in results and results[name][0]]
        fallback = min(have, key=lambda name: results[name][1], default=None)
        if len(results) == len(pending):
            if fallback is not None:
                answer(fallback, results[fallback][0])
            break

        # Lyrics are in while a provider that may have better ones is still
        # thinking. Give it a short grace, then stop waiting — a
        # stalled connection should not hold a good answer hostage.
        if fallback is not None:
            if fallback_since is None:
                fallback_since = time.monotonic()
            elif time.monotonic() - fallback_since >= FALLBACK_GRACE:
                answer(fallback, results[fallback][0])

        time.sleep(0.05)

    if last_error is not None:
        emit({"status": "error", "message": str(last_error)}, request_id)
    else:
        emit({"status": "not_found"}, request_id)
    os._exit(0)


if __name__ == "__main__":
    main()
