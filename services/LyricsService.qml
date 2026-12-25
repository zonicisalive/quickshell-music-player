pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "../common"
import "../services"

Singleton {
    id: root

    readonly property MprisPlayer activePlayer: MprisController.activePlayer

    property int subscribers: 0
    readonly property bool active: root.subscribers > 0
    // For what will show lyrics again when it is back in sight: they are kept
    // found and their timing heard, but nothing follows them meanwhile.
    property int waiting: 0
    readonly property bool wanted: root.active || root.waiting > 0
    // Views that go by the position even when there are no lyrics.
    property int followers: 0

    property var lyricsLines: []
    property int activeIndex: -1
    property real currentPosition: 0
    property string status: "idle"

    readonly property int before: 3
    readonly property int after: 3
    readonly property int total: 7
    property var slots: ["", "", "", "", "", "", ""]

    property int _requestSerial: 0
    property string _latestRequestId: ""
    property string _latestTrackKey: ""
    property string _publishedTrackKey: ""
    property var _pendingRequest: null
    property string _runningRequestId: ""
    property string _runningTrackKey: ""

    function subscribe(): void {
        root.subscribers++;
    }

    function unsubscribe(): void {
        root.subscribers = Math.max(0, root.subscribers - 1);
    }

    // ── Slow computers ───────────────────────────────────────────────────
    // How far the moving lyrics go to spare the computer: 0 not at all, 1 performance
    // mode (30 steps a second, no blur, less trimming), 2 drawn at two thirds of the
    // size as well. By itself, unless `folioLight` says "on" or "off".
    readonly property string lightness: Config.options?.media?.folioLight ?? "auto"
    readonly property int lightLevel: root.lightness === "off" ? 0 : Math.max(root.lightness === "on" ? 1 : 0, root.found)
    readonly property bool light: root.lightLevel > 0
    // Known from the start: a processor of four threads or fewer, which comes with
    // graphics of the same kind.
    readonly property bool weak: root.lightness === "on" || (root.lightness === "auto" && root._threads <= 4)
    readonly property int _threads: (online.text().trim() || "0-63").split(",").reduce((sum, part) => {
        const ends = part.split("-").map(Number);
        return sum + (ends[1] ?? ends[0]) - ends[0] + 1;
    }, 0)
    FileView { id: online; path: "/sys/devices/system/cpu/online"; blockLoading: true; printErrors: false }
    // What was found out by watching, for as long as the shell runs.
    property int found: root._threads <= 4 ? 1 : 0
    property real _watched: 0
    property real _late: 0
    property int _misses: 0
    property double _toldFrom: 0
    property double _toldLast: 0
    // Told by a view how long each of its steps took, in ms. The changes between lines
    // are where it is seen first, in bursts, so it goes by short stretches: two in a
    // row with a quarter of the time in late steps, or one with over half. For the
    // second level, which can be seen, three with well over a third.
    function clocked(took: real): void {
        if (root.lightness === "off" || root.lightLevel > 1 || took <= 0 || took > 600)
            return;
        // A page that has only just come up is still being set.
        const now = Date.now();
        if (now - root._toldLast > 1000) {
            root._toldFrom = now;
            root._watched = root._late = root._misses = 0;
        }
        root._toldLast = now;
        if (now - root._toldFrom < 2500)
            return;
        root._watched += took;
        if (took > (root.light ? 70 : 30))
            root._late += took;
        if (root._watched < 3000)
            return;
        const late = root._late / root._watched;
        root._misses = late > (root.light ? 0.38 : 0.25) ? root._misses + 1 : 0;
        root._watched = root._late = 0;
        if (root._misses < (root.light ? 3 : 2) && (root.light || late < 0.5))
            return;
        root._misses = 0;
        root.found = root.lightLevel + 1;
    }

    // ── Timing ───────────────────────────────────────────────────────────
    // How much later than written the lyrics are sung, as far as can be heard;
    // see scripts/lyrics/sync.py. `currentPosition` is the place in the lyrics,
    // the player's own position less this.
    readonly property bool autoSync: Config.options?.media?.lyricsAutoSync ?? true
    // Lyrics can run away from a song, so it is told along the song:
    // [[seconds in the lyrics, shift]...], straight from point to point.
    property var shiftPoints: []
    property real shift: 0
    property real _shiftedAt: 0
    // What the listener set by ear for this song, in seconds; gone with the song.
    // `_settled` undoes what is heard after that, so that it stays as they set it.
    property real nudge: 0
    property real _settled: 0
    function nudgeBy(by: real): void {
        root.nudge = Math.max(-10, Math.min(10, Math.round((root.nudge + by) * 10) / 10));
        if (root.nudge === 0)
            root._settled = 0;
    }
    // Other versions' times for the same lines, for sync.py to choose from.
    property var _timings: []

    function shiftAt(seconds: real): real {
        const points = root.autoSync ? root.shiftPoints : [];
        if (points.length === 0)
            return 0;
        for (let i = 1; i < points.length; i++) {
            const [a, before] = points[i - 1], [b, after] = points[i];
            if (seconds < b)
                return before + (after - before) * Math.max(0, seconds - a) / Math.max(0.001, b - a);
        }
        return points[points.length - 1][1];
    }
    // Brings `shift` to where it should be: at once if nobody was watching, else
    // no faster than the song goes, so the lyrics wait or hurry but never jump.
    function _followShift(player: real): void {
        const wanted = root.shiftAt(player - root.shift) + root._settled + root.nudge;
        const now = Date.now();
        const since = now - root._shiftedAt;
        root._shiftedAt = now;
        const most = since > 400 ? 1000 : since / 1000 * 0.9;
        root.shift += Math.max(-most, Math.min(most, wanted - root.shift));
    }

    // What was found is kept for the next time: a few bytes a song, the shift and
    // how much it grows a second, by a short hash of the song and its lyrics.
    readonly property int _mostKept: 2000
    property var _kept: ({})
    FileView {
        id: keptFile
        path: Quickshell.statePath("lyrics-timing.json")
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                root._kept = JSON.parse(keptFile.text()) ?? {};
            } catch (e) {}
        }
    }
    // Once a song: when it is over, or after a while without a correction.
    Timer {
        id: keepSoon
        interval: 90000
        onTriggered: root._write()
    }
    function _write(): void {
        keepSoon.stop();
        keptFile.setText(JSON.stringify(root._kept));
    }
    on_PublishedTrackKeyChanged: if (keepSoon.running) root._write()
    Component.onDestruction: if (keepSoon.running) root._write()
    function _songMark(): string {
        const track = JSON.parse(root._publishedTrackKey);
        const lines = root.lyricsLines;
        return "s" + Qt.md5([track[2], track[3], track[5], lines.length, lines[lines.length - 1]?.time].join("|")).slice(0, 10);
    }
    function _keep(line: var): void {
        const mark = root._songMark(), before = root._kept[mark];
        // Near enough: not worth a write.
        if (before && Math.abs(before[0] - line[0]) < 0.08 && Math.abs(before[1] - line[1]) < 0.0004)
            return;
        // The last one heard goes last, and the first are dropped.
        delete root._kept[mark];
        root._kept[mark] = line;
        const marks = Object.keys(root._kept);
        for (let i = 0; i < marks.length - root._mostKept; i++)
            delete root._kept[marks[i]];
        keepSoon.restart();
    }
    function _recall(): void {
        const line = root._kept[root._songMark()];
        root.shiftPoints = line ? [[0, line[0]], [1000, line[0] + 1000 * line[1]]] : [];
        root._shiftedAt = 0;
    }

    // It takes a minute or so of singing to tell, so a song that was begun is
    // heard on with while nothing shows its lyrics, a window being in front.
    readonly property bool _sameSong: root._publishedTrackKey !== "" && root._publishedTrackKey === root._snapshot().key
    readonly property bool _listening: root.autoSync && (root.wanted || root._sameSong) && root.status === "ok" && root.lyricsLines.length > 6

    Process {
        id: syncProc
        // Kept through a pause; it doesn't listen then.
        running: root._listening
        command: ["python3", Qt.resolvedUrl("../scripts/lyrics/sync.py").toString().replace("file://", "")]
        stdinEnabled: true
        onRunningChanged: if (syncProc.running) root._tellSong()
        stdout: SplitParser {
            onRead: line => {
                try {
                    const heard = JSON.parse(line);
                    if (heard.song !== root._publishedTrackKey)
                        return;
                    const at = root.currentPosition, before = root.shiftAt(at);
                    root.shiftPoints = heard.points;
                    if (root.nudge !== 0)
                        root._settled += before - root.shiftAt(at);
                    root._keep(heard.line);
                } catch (e) {}
            }
        }
    }
    function _tellSong(): void {
        const player = root.activePlayer;
        const app = MprisController.isYtMusicActive ? "mpv" : (player?.desktopEntry || player?.identity || "");
        syncProc.write(JSON.stringify({
            song: root._publishedTrackKey, app: app,
            lines: root.lyricsLines.map(line => ({ t: line.time, text: line.text, words: line.words ?? undefined })),
            timings: root._timings,
            guess: root._kept[root._songMark()]
        }) + "\n");
        root._tellPosition();
    }
    function _tellPosition(): void {
        if (syncProc.running)
            syncProc.write(JSON.stringify({ now: Date.now() / 1000, pos: root._estimatedPosition(), playing: root._playing }) + "\n");
    }
    Timer {
        interval: 1000
        repeat: true
        running: syncProc.running && root._playing
        onTriggered: {
            // Nothing else follows the player then. Only here: right when it
            // stops or starts, what it reports is out of date.
            if (!root.active)
                root._readPosition();
            root._tellPosition();
        }
    }

    property real _ignoreReportedUntil: 0

    function seekToTime(seconds: real): void {
        if (typeof seconds !== "number" || isNaN(seconds))
            return;
        // Asked for by its place in the lyrics.
        root.shift = root.shiftAt(seconds) + root._settled + root.nudge;
        const target = Math.max(0, seconds + root.shift);
        root.currentPosition = target - root.shift;
        root._reanchor(target);
        root._lastReported = target;
        // Ignore stale D-Bus reports for 800ms after seeking so player doesn't bounce back
        root._ignoreReportedUntil = Date.now() + 800;

        let idx = -1;
        for (let i = 0; i < root.lyricsLines.length; i++) {
            if (root.lyricsLines[i].time <= root.currentPosition)
                idx = i;
            else
                break;
        }
        root.activeIndex = idx;
        root.slots = root.buildSlots(idx);

        const isYt = (YtMusic.mpvPlayer && root.activePlayer === YtMusic.mpvPlayer) || MprisController._isYtMusicMpv(root.activePlayer);
        if (isYt) {
            YtMusic.seek(target);
        } else if (root.activePlayer) {
            const dbusName = root.activePlayer.dbusName || "";
            const playerName = dbusName.replace("org.mpris.MediaPlayer2.", "");
            if (playerName !== "") {
                Quickshell.execDetached(["playerctl", "-p", playerName, "position", String(target)]);
            } else {
                Quickshell.execDetached(["playerctl", "position", String(target)]);
            }
        }
    }

    function buildSlots(idx: int): var {
        const result = [];
        for (let i = 0; i < root.total; i++) {
            const lineIdx = idx - root.before + i;
            if (lineIdx >= 0 && lineIdx < root.lyricsLines.length)
                result.push(root.lyricsLines[lineIdx].text || "♪");
            else
                result.push("");
        }
        return result;
    }

    function _clearPublished(): void {
        root.lyricsLines = [];
        root.activeIndex = -1;
        root.slots = ["", "", "", "", "", "", ""];
        root._publishedTrackKey = "";
        root.shiftPoints = [];
        root._timings = [];
        root.nudge = 0;
        root._settled = 0;
        root.shift = 0;
        root._lastReported = -1;
        root._reanchor(0);
    }

    function _snapshot(): var {
        const player = root.activePlayer;
        const title = player?.trackTitle ?? "";
        const artist = player?.trackArtist ?? "";
        const album = player?.trackAlbum ?? "";
        const duration = player?.length ?? 0;
        // AMLL indexes word-level lyrics by Spotify track id, and MPRIS already
        // carries it as /com/spotify/track/<id> — no searching required.
        const trackId = String(player?.metadata?.["mpris:trackid"] ?? "");
        const spotifyId = trackId.includes("/spotify/track/") ? trackId.split("/").pop() : "";
        const key = JSON.stringify([
            player?.dbusName ?? "",
            player?.uniqueId ?? 0,
            title,
            artist,
            album,
            Math.floor(duration)
        ]);
        return {
            key: key,
            spotifyId: spotifyId,
            title: title,
            artist: artist,
            album: album,
            duration: duration
        };
    }

    function _invalidateRequests(): void {
        root._requestSerial++;
        root._latestRequestId = String(root._requestSerial);
        root._pendingRequest = null;
        if (lyricsProc.running)
            lyricsProc.running = false;
    }

    function scheduleRefresh(): void {
        if (!root.wanted) {
            refreshTimer.stop();
            root._invalidateRequests();
            return;
        }
        refreshTimer.restart();
    }

    function _queueCurrentTrack(): void {
        if (!root.wanted)
            return;

        const snapshot = root._snapshot();
        const settled = root.status === "ok" || root.status === "not_found"
            || root.status === "no_info" || root.status === "error";
        const inFlight = lyricsProc.running || root._pendingRequest !== null;
        if (snapshot.key === root._latestTrackKey && (settled || inFlight))
            return;

        if (snapshot.key !== root._publishedTrackKey)
            root._clearPublished();

        root._requestSerial++;
        const requestId = String(root._requestSerial);
        root._latestRequestId = requestId;
        root._latestTrackKey = snapshot.key;
        const player = root.activePlayer;
        const isVideoPlayer = MprisController._isBrowserPlayer(player) || MprisController._isBrowserYoutubePlayer(player);
        if (!snapshot.title || !snapshot.artist || isVideoPlayer) {
            root._pendingRequest = null;
            if (lyricsProc.running)
                lyricsProc.running = false;
            root._publishFailure(requestId, "no_info");
            return;
        }

        root._pendingRequest = {
            requestId: requestId,
            trackKey: snapshot.key,
            spotifyId: snapshot.spotifyId,
            title: snapshot.title,
            artist: snapshot.artist,
            album: snapshot.album,
            duration: snapshot.duration
        };
        root.status = "loading";

        if (lyricsProc.running)
            lyricsProc.running = false;
        else
            root._startPendingRequest();
    }

    function _startPendingRequest(): void {
        if (!root.wanted || root._pendingRequest === null || lyricsProc.running)
            return;

        const request = root._pendingRequest;
        if (request.requestId !== root._latestRequestId) {
            root._pendingRequest = null;
            return;
        }

        root._pendingRequest = null;
        root._runningRequestId = request.requestId;
        root._runningTrackKey = request.trackKey;
        lyricsProc.command = [
            "python3",
            Qt.resolvedUrl("../scripts/lyrics/lyrics.py").toString().replace("file://", ""),
            request.title,
            request.artist,
            request.album,
            String(Math.floor(request.duration)),
            request.requestId,
            request.spotifyId ?? ""
        ];
        lyricsProc.running = true;
    }

    function _publishFailure(requestId: string, nextStatus: string): void {
        Qt.callLater(() => {
            if (!root.wanted || requestId !== root._latestRequestId)
                return;
            root.status = nextStatus;
            root._clearPublished();
            root._scheduleRetry(nextStatus);
        });
    }

    // Self-healing. "error" means a provider could not be reached (a stalled
    // connection, a rate limit), not that the song has no lyrics — and an error
    // counted as settled, so one bad moment used to stick until the track
    // changed. Retry it a few times with growing gaps. "not_found" is a real
    // answer from every provider and is left alone.
    readonly property var _retryDelays: [4000, 15000, 45000]
    property int _retryCount: 0
    property string _retryTrackKey: ""

    function _scheduleRetry(status: string): void {
        if (status !== "error") {
            root._retryCount = 0;
            return;
        }
        const key = root._latestTrackKey;
        if (key !== root._retryTrackKey) {
            root._retryTrackKey = key;
            root._retryCount = 0;
        }
        if (root._retryCount >= root._retryDelays.length)
            return;
        retryTimer.interval = root._retryDelays[root._retryCount];
        root._retryCount++;
        retryTimer.restart();
    }

    Timer {
        id: retryTimer
        repeat: false
        onTriggered: {
            // Only retry the track that failed; a new track brings its own fetch.
            if (!root.wanted || root.status !== "error"
                    || root._snapshot().key !== root._retryTrackKey)
                return;
            root._latestTrackKey = "";
            root._queueCurrentTrack();
        }
    }

    function _publishSuccess(requestId: string, lines: var, timings: var): void {
        Qt.callLater(() => {
            if (!root.wanted || requestId !== root._latestRequestId)
                return;

            root._retryCount = 0;
            root.lyricsLines = lines;
            root.activeIndex = -1;
            root.slots = root.buildSlots(-1);
            root._lastReported = -1;
            const reported = root.activePlayer?.position ?? 0;
            root._reanchor(reported);
            root._publishedTrackKey = root._latestTrackKey;
            root._timings = timings;
            root._recall();
            root.status = "ok";
            if (syncProc.running)
                root._tellSong();
        });
    }

    onWantedChanged: root.scheduleRefresh()
    onActivePlayerChanged: root.scheduleRefresh()

    Timer {
        id: refreshTimer
        interval: 350
        repeat: false
        onTriggered: root._queueCurrentTrack()
    }

    property real _anchorPos: 0
    property real _anchorMs: 0
    property real _lastReported: -1

    readonly property bool _playing: root.activePlayer?.isPlaying ?? false

    function _reanchor(pos: real): void {
        root._anchorPos = pos;
        root._anchorMs = Date.now();
    }

    function _readPosition(): void {
        const reported = root.activePlayer?.position ?? 0;
        if (reported === root._lastReported)
            return;
        root._lastReported = reported;
        if (reported > 0 || root._anchorPos === 0)
            root._reanchor(reported);
    }

    function _estimatedPosition(): real {
        if (!root._playing)
            return root._anchorPos;
        return root._anchorPos + (Date.now() - root._anchorMs) / 1000;
    }

    on_PlayingChanged: {
        // `_playing` is the new state: up to a pause the time ran, during it not.
        root._reanchor(root._anchorPos + (root._playing ? 0 : (Date.now() - root._anchorMs) / 1000));
        root._tellPosition();
    }

    Timer {
        id: syncTimer
        interval: 50
        repeat: true
        running: root.active && (root.followers > 0 || (root.status === "ok" && root.lyricsLines.length > 0))
        onTriggered: {
            if (Date.now() < root._ignoreReportedUntil) {
                root._followShift(root._estimatedPosition());
                const pos = root._estimatedPosition() - root.shift;
                root.currentPosition = pos;
                let idx = -1;
                for (let i = 0; i < root.lyricsLines.length; i++) {
                    if (root.lyricsLines[i].time <= pos)
                        idx = i;
                    else
                        break;
                }
                if (idx !== root.activeIndex) {
                    root.activeIndex = idx;
                    root.slots = root.buildSlots(idx);
                }
                return;
            }

            root._readPosition();
            root._followShift(root._estimatedPosition());
            const pos = root._estimatedPosition() - root.shift;
            root.currentPosition = pos;
            let idx = -1;
            for (let i = 0; i < root.lyricsLines.length; i++) {
                if (root.lyricsLines[i].time <= pos)
                    idx = i;
                else
                    break;
            }
            if (idx !== root.activeIndex) {
                root.activeIndex = idx;
                root.slots = root.buildSlots(idx);
            }
        }
    }

    Process {
        id: lyricsProc
        running: false

        stdout: StdioCollector {
            id: lyricsCollector
            onStreamFinished: {
                const raw = lyricsCollector.text.trim();
                if (raw.length === 0)
                    return;

                let payload;
                try {
                    payload = JSON.parse(raw);
                } catch (e) {
                    if (root._runningRequestId !== ""
                            && root._runningRequestId === root._latestRequestId)
                        console.log("LyricsService: unparseable output from lyrics.py:", raw.slice(0, 200));
                    return;
                }

                const requestId = String(payload.requestId ?? "");
                if (requestId === "" || requestId !== root._runningRequestId
                        || requestId !== root._latestRequestId)
                    return;

                if (payload.status !== "ok") {
                    if (payload.status === "error")
                        console.log("LyricsService:", payload.message ?? "unknown error");
                    root._publishFailure(requestId,
                        payload.status === "no_info" ? "no_info"
                            : payload.status === "error" ? "error" : "not_found");
                    return;
                }

                const lines = (payload.lines ?? [])
                    .filter(line => typeof line.t === "number")
                    .map(line => ({
                        time: line.t,
                        text: line.text ?? "",
                        // Present only for word-level providers; the renderer
                        // falls back to its own estimate when absent.
                        words: Array.isArray(line.words) ? line.words : null
                    }));

                if (lines.length === 0) {
                    root._publishFailure(requestId, "not_found");
                    return;
                }

                root._publishSuccess(requestId, lines, payload.timings ?? []);
            }
        }

        onExited: {
            root._runningRequestId = "";
            root._runningTrackKey = "";
            Qt.callLater(root._startPendingRequest);
        }
    }

    Connections {
        target: root.activePlayer

        function onPostTrackChanged(): void {
            root.scheduleRefresh();
        }

        function onTrackTitleChanged(): void {
            root.scheduleRefresh();
        }

        function onTrackArtistChanged(): void {
            root.scheduleRefresh();
        }

        function onTrackAlbumChanged(): void {
            root.scheduleRefresh();
        }

        function onLengthChanged(): void {
            root.scheduleRefresh();
        }
    }
}
