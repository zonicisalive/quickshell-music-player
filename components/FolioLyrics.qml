pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import Quickshell
import "../common"
import "../services"
import "folio"
import "folio/folio.js" as Folio
import "folio/feel.js" as Feel
import "lyricsWords.js" as LyricsWords

// Folio: lyrics as moving type on a printed page. Two tones only, tinted by the
// album art, and no glow; the composition does the work. Each section of the
// song gets a scene to suit how fast it is sung, and a chorus turns the page
// from paper to ink (see folio/folio.js for how the song is read).
Item {
    id: page
    clip: true
    // Where even that is too much, the page is drawn smaller and put on the screen
    // larger.
    layer.enabled: LyricsService.lightLevel > 1 && page.width > 900
    layer.smooth: true
    layer.textureSize: Qt.size(Math.ceil(page.width * 2 / 3), Math.ceil(page.height * 2 / 3))

    // PlayerLyrics, for its fonts, size setting and insets.
    required property var host

    // A song without lyrics gets a page of its title, its artist and its cover.
    readonly property bool wordless: !page.between && (host.wordless ?? false)
    // Not known yet whether there are any.
    readonly property bool waiting: page.between || (!page.wordless && LyricsService.lyricsLines.length === 0)
    // Another song has begun, but the lyrics are the last one's still.
    property bool between: false
    Connections {
        target: LyricsService
        function onStatusChanged(): void { page.between = false; }
    }
    Timer { id: moved; interval: 1500; onTriggered: page.between = false }
    readonly property var cards: page.wordless
        ? Folio.songCards(page.songTitle, page.songArtist, Config.options?.media?.folioDisabledScenes ?? []) : null
    readonly property var lines: page.between ? [] : page.cards?.lines ?? LyricsService.lyricsLines
    readonly property real pos: LyricsService.currentPosition
    readonly property var plan: page.cards?.plan ?? Folio.analyse(page.lines, Config.options?.media?.folioDisabledScenes ?? [],
        Config.options?.media?.folioSceneChange ?? 3)
    readonly property string tone: Config.options?.media?.folioPage ?? "auto"

    // A line's scene is set up just before it is sung, so the page is already
    // moving when the first word lands.
    readonly property int index: {
        const last = page.latest;
        const at = page.wordless ? Folio.lineAt(page.lines, page.pos) : LyricsService.activeIndex;
        const next = page.lines[at + 1];
        // Sooner when the page has to turn as well, which takes a while.
        const due = next && next.time - page.pos < (page.crossing(at + 1) && !page.hurried(at + 1) ? 0.46 : page.toneAt(at + 1) !== page.toneAt(at) ? 0.5 : Folio.isFast(page.sceneFor(at + 1).scene) && !page.hurried(at + 1) ? 0.32 : 0.26) ? at + 1 : at;
        // Once a line is up it stays: neither another scene, with less time to set
        // up, nor a player that is a moment behind itself takes it down again.
        if (due !== last.line - 1 || last.lines !== page.lines || page.lines[last.line].time - page.pos > 1) {
            last.line = due;
            last.lines = page.lines;
        }
        return last.line;
    }
    // Not to be bound to: `index` remembers in it which line it was.
    readonly property var latest: ({ line: -1, lines: null })

    // Whether that line or the one before it is a 3D scene: the camera then goes from
    // one to the other; see FolioCross.
    function crossing(index: int): bool {
        const built = kind => ["stage", "space"].includes(Folio.engineOf(kind));
        return page.joins && page.cameraStrength > 0 && index > 0 && (built(page.sceneFor(index).scene) || built(page.sceneFor(index - 1).scene));
    }

    // Lines the music has changed the plan for; see decide() and onDrop.
    property var live: ({})
    // The lines it was asked for already.
    property var decided: ({})
    function sceneFor(index: int): var {
        return page.live[index] ?? page.plan[index] ?? ({ section: -1, scene: "blade", dark: false });
    }
    function darkFor(index: int): bool {
        return page.tone === "dark" || (page.tone !== "light" && page.sceneFor(index).dark);
    }
    function wordsFor(index: int): var {
        const words = Folio.breakLongRuns(LyricsWords.wordsFor(page.lines, index));
        if (!page.acting && !page.accent)
            return words;
        const line = page.sceneFor(index);
        const sung = Folio.perform(words, (page.lines[index]?.words?.length ?? 0) > 0,
            page.accent !== null && ((page.plan[index]?.dark ?? false) || line.drop === true));
        if (page.acting && page.feeling)
            return Feel.felt(sung, page.lines[index - 1]?.text);
        return page.acting ? sung : sung.map((word, i) => Object.assign({ key: word.key }, words[i]));
    }

    // ── Type ─────────────────────────────────────────────────────────────
    readonly property real textScale: host.sizeScale ?? 1
    // Share of the stage a line may take up.
    readonly property real fill: Math.max(0.35, Math.min(0.94, 0.86 * page.textScale))

    function family(face: string): string {
        return face === "plain" ? Appearance.font.family.main : host.styleFont(face === "heavy" ? "heavy" : "serif");
    }
    function weight(face: string): int {
        return face === "plain" ? Font.Bold : Font.Normal;
    }
    // The serif is a variable font. Its weight has to be set on the axis: asked
    // for by name, Qt smears the regular cut instead of using the bold one.
    function axes(face: string): var {
        return face === "serif" ? { wght: 500 } : face === "serifBold" ? { wght: 800 } : {};
    }
    // The heavy face is always set in capitals.
    function shape(face: string, text: string): string {
        return face === "heavy" ? text.toUpperCase() : text;
    }

    FontMetrics { id: heavyMetrics; font.family: page.family("heavy"); font.pixelSize: 100 }
    FontMetrics { id: serifMetrics; font.family: page.family("serif"); font.variableAxes: page.axes("serif"); font.pixelSize: 100 }
    FontMetrics { id: boldMetrics; font.family: page.family("serifBold"); font.variableAxes: page.axes("serifBold"); font.pixelSize: 100 }
    FontMetrics { id: plainMetrics; font.family: page.family("plain"); font.weight: page.weight("plain"); font.pixelSize: 100 }

    // Width of a word in ems.
    function em(face: string, text: string): real {
        const metrics = face === "heavy" ? heavyMetrics : face === "serif" ? serifMetrics
            : face === "serifBold" ? boldMetrics : plainMetrics;
        // Measure again once a font has loaded.
        void metrics.height;
        return metrics.advanceWidth(page.shape(face, text)) / 100;
    }

    // Where the ink of some text starts, from its baseline down, and how tall it
    // is, in ems.
    function inkBox(face: string, text: string): var {
        const metrics = face === "heavy" ? heavyMetrics : face === "serif" ? serifMetrics
            : face === "serifBold" ? boldMetrics : plainMetrics;
        const box = metrics.tightBoundingRect(page.shape(face, text));
        return { top: box.y / 100, tall: box.height / 100 };
    }

    // The same with room to stretch, for a word that is held.
    function room(face: string, word: var): real {
        return page.em(face, word.text) * (word.wide ?? 1);
    }

    // ── Singing ──────────────────────────────────────────────────────────
    // Words act out how they are sung; see FolioActor.
    readonly property bool acting: Config.options?.media?.folioActing ?? true
    // Some words show what they mean, like "fire" and "fall"; see feel.js.
    readonly property bool feeling: Config.options?.media?.folioFeelings ?? true
    // How hard the voice is pushing at this moment, and how hushed it is. About
    // one word in twenty of an ordinary song counts as shouted.
    function shoutNow(): real {
        return beats.heard ? Math.max(0, Math.min(1, (beats.voice - 1.45) / 0.35)) : 0;
    }
    function softNow(): real {
        return beats.heard ? Math.max(0, Math.min(1, (0.6 - beats.voice) / 0.25)) : 0;
    }
    // A shout jolts the view.
    function knock(force: real): void {
        if (force < 0.5 || knockAnimation.running)
            return;
        knockAnimation.from = force;
        knockAnimation.start();
    }
    property real jolt: 0
    NumberAnimation { id: knockAnimation; target: page; property: "jolt"; to: 0; duration: 340 }

    // ── Colour ───────────────────────────────────────────────────────────
    property color tint: host.indicatorColor
    Behavior on tint { enabled: Appearance.animationsEnabled; ColorAnimation { duration: 820; easing.type: Easing.InOutSine } }
    function lightOf(tint: color): color { return Qt.hsla(Math.max(0, tint.hslHue), 0.24 * Math.min(1, tint.hslSaturation * 1.4), 0.80, 1); }
    function darkOf(tint: color): color { return Qt.hsla(Math.max(0, tint.hslHue), 0.3 * Math.min(1, tint.hslSaturation * 1.4), 0.085, 1); }
    readonly property color lightTone: page.lightOf(page.tint)
    readonly property color darkTone: page.darkOf(page.tint)
    function inkFor(dark: bool): color { return dark ? page.lightTone : page.darkTone; }
    function paperFor(dark: bool): color { return dark ? page.darkTone : page.lightTone; }

    // A song opens on black, until its first words.
    readonly property int firstLine: page.lines.findIndex(line => (line.text ?? "").trim() !== "")
    function toneAt(index: int): bool {
        return page.waiting || index < page.firstLine ? page.tone !== "light" : page.darkFor(index);
    }
    readonly property bool dark: page.toneAt(page.index)
    // One strong colour from the cover, for the few things that should stand
    // out: a chorus's key words, a drop, a side of the block. A cover without
    // one leaves the page black and white.
    ColorQuantizer {
        id: coverColors
        source: page.accented ? page.songArt : ""
        depth: 4
        rescaleSize: 64
    }
    readonly property bool accented: Config.options?.media?.folioAccent ?? true
    readonly property var accent: {
        let best = null, most = 0.2;
        for (const color of page.accented ? coverColors.colors : []) {
            const strength = color.hsvSaturation * Math.sqrt(color.hsvValue);
            if (strength > most) {
                most = strength;
                best = color;
            }
        }
        return best === null ? null : Qt.hsla(Math.max(0, best.hslHue), Math.max(0.62, best.hslSaturation), Math.max(0.38, Math.min(0.62, best.hslLightness)), 1);
    }
    readonly property color accentOnDark: page.accent === null ? page.lightTone : ColorUtils.ensureReadable(page.accent, page.darkTone, 5)
    readonly property color accentOnLight: page.accent === null ? page.darkTone : ColorUtils.ensureReadable(page.accent, page.lightTone, 3.4)
    // It in place of `tone`, as light or dark as that is.
    function accentFor(tone: color): color {
        return page.accent === null ? tone : tone.hslLightness > 0.5 ? page.accentOnDark : page.accentOnLight;
    }

    // For hosts that draw controls over the page.
    // They fade by themselves, so these are the tones it is going to.
    readonly property color ink: page.dark ? page.lightOf(host.indicatorColor) : page.darkOf(host.indicatorColor)
    readonly property color paper: page.dark ? page.darkOf(host.indicatorColor) : page.lightOf(host.indicatorColor)

    // ── Page ─────────────────────────────────────────────────────────────
    // The tone the page is showing; it follows `dark` once a turnover is done.
    property bool shownDark: false

    FolioGround {
        id: ground
        led: page.ticks
        anchors.fill: parent
        dark: page.shownDark
        paper: page.paperFor(page.shownDark)
        step: page.index
        pulse: beats.pulse
    }

    // Under the scenes and over the ground, so a carried shape reads as part of
    // the page.
    // On a drop the accent comes over the page first, just ahead of its new tone.
    FolioTurnover {
        id: flare
        anchors.fill: parent
    }
    FolioTurnover {
        id: turnover
        anchors.fill: parent
        property bool dark: false
        color: page.paperFor(dark)
        onDone: {
            // Covered by now, and not to show again as this clears.
            flare.cancel();
            page.shownDark = turnover.dark;
        }
    }
    // Turn the page to the tone its line wants, if it isn't already on its way.
    property bool turnedTo: false
    function turn(way: string, from: var): void {
        if (page.turnedTo === page.dark)
            return;
        page.turnedTo = page.dark;
        if (!Appearance.animationsEnabled) {
            turnover.cancel();
            flare.cancel();
            page.shownDark = page.dark;
            return;
        }
        // Turned again before the last one finished.
        if (turnover.visible)
            page.shownDark = turnover.dark;
        turnover.dark = page.dark;
        const flash = page.accent !== null && page.sceneFor(page.index).drop === true;
        if (flash) {
            flare.color = page.accent;
            flare.start(page.index, way, from, 0);
        }
        turnover.time = page.hurried(page.index) ? 400 : page.quickAt(page.index) > 0.5 ? 560 : 820;
        turnover.start(page.index, way, from, flash ? 190 : 0);
    }
    onDarkChanged: Qt.callLater(page.resync)

    // ── The music ────────────────────────────────────────────────────────
    readonly property bool follow: Config.options?.media?.folioFollow ?? true
    readonly property bool hearing: page.follow && beats.heard
    readonly property real pulse: beats.pulse
    // Everything moves less in quiet passages and more in loud ones.
    readonly property real vigour: page.hearing ? 0.55 + 0.9 * beats.energy : 1
    // The view keeps calmer while there is a lot to read.
    readonly property real heardStrength: page.cameraStrength * page.vigour * (1 - 0.5 * page.quickAt(page.index))
    // The same, but it only changes with the drift, not on every refresh.
    property real moveStrength: page.cameraStrength
    onHeardStrengthChanged: if (!page.ticks) page.moveStrength = page.heardStrength
    function quickAt(index: int): real {
        return Math.max(0, Math.min(1, ((page.plan[index]?.rush ?? 0) - 2.6) / 0.6));
    }
    // Five words a second in its fastest line, or more: see section.rush.
    function hurried(index: int): bool {
        return (page.plan[index]?.rush ?? 0) >= Folio.FAST;
    }
    readonly property real tension: page.hearing ? beats.tension * page.cameraStrength : 0
    // Jumps up on a drop.
    property real punch: 0
    NumberAnimation { id: punchAnimation; target: page; property: "punch"; from: 1; to: 0; duration: 620; easing.type: Easing.OutQuint }

    // As a section starts: if the music is much calmer or bigger than its words
    // suggested, give it a scene that suits. Choruses keep theirs.
    function decide(index: int): void {
        const planned = page.plan[index];
        if (!page.hearing || !planned || planned.dark || page.live[index] || page.decided[index]
                || page.plan[index - 1]?.section === planned.section)
            return;
        page.decided[index] = true;
        const tier = beats.energy > 0.68 ? 2 : beats.energy < 0.3 ? 0 : -1;
        if (tier >= 0 && !Folio.suits(planned.scene, tier))
            page.recast(index, tier, false);
    }
    // Change the scene from a line to the end of its section.
    function recast(index: int, tier: int, flip: bool): void {
        const planned = page.sceneFor(index);
        const scene = Folio.pick(tier, Config.options?.media?.folioDisabledScenes ?? [],
            page.sceneFor(index - 1).scene, index, planned.rush);
        const live = Object.assign({}, page.live);
        for (let i = index; i < page.plan.length && page.sceneFor(i).section === planned.section; i++)
            live[i] = { section: 1000 + index, scene: scene || planned.scene, dark: flip ? !page.dark : planned.dark, drop: flip, rush: planned.rush };
        page.live = live;
    }
    // A drop: the page jumps, and turns over into a big scene: at once if nobody is
    // singing, else with the next line. A line keeps the scene it began in.
    function onDrop(): void {
        punchAnimation.restart();
        if (page.resting) {
            page.restTurns++;
            return;
        }
        if (page.index + 1 < page.plan.length)
            page.recast(page.index + 1, 2, true);
    }

    // ── Camera ───────────────────────────────────────────────────────────
    // A slow move across each line, a different one from line to line, and a
    // small bump on every beat. Both can be scaled or stopped in the settings.
    readonly property real cameraStrength:
        ({ off: 0, subtle: 0.5, normal: 1, strong: 1.8 })[Config.options?.media?.folioCamera ?? "normal"] ?? 1
    readonly property var shots: [
        { from: 0, to: 1, roll: 0, x: 0, y: 0 },          // push in
        { from: 0.6, to: 0.6, roll: 0, x: 1, y: 0 },      // slide across
        { from: 1, to: 0, roll: 0, x: 0, y: 0 },          // pull back
        { from: 0.3, to: 0.8, roll: 1, x: 0, y: 0 },      // push with a roll
        { from: 0.6, to: 0.6, roll: 0, x: 0, y: 1 },      // rise
        { from: 0.3, to: 0.8, roll: -1, x: 0, y: 0 },
        { from: 0.6, to: 0.6, roll: 0, x: -1, y: 0 }
    ]
    property var shot: shots[0]
    // -1..1 through the current line.
    property real take: 0
    // Seconds from one end to the other.
    property real takeLength: 4

    // Slow time for the words to drift on. It runs while the song does, and
    // eases to a stop with it.
    property real clock: 0
    property bool moving: false
    property real clockRate: page.moving ? 1 : 0
    Behavior on clockRate { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
    readonly property real heard: LyricsService.currentPosition
    onHeardChanged: {
        page.moving = true;
        stillTimer.restart();
    }
    Timer { id: stillTimer; interval: 900; onTriggered: page.moving = false }
    // The clock for what only creeps: words hanging in place and the camera. In a
    // small page half the steps do, each still less than a pixel.
    property real drift: 0
    onTicksChanged: ticking.last = Date.now()
    readonly property bool ticks: page.visible && Appearance.animationsEnabled && page.cameraStrength > 0 && page.clockRate > 0
    // On a screen that is no faster than that anyway, a step for each of its frames:
    // evener, and none for nothing. How fast it is is seen from the first few.
    property bool framed: false
    FrameAnimation {
        property bool known: false
        property var seen: []
        running: page.ticks && !page.light && (page.framed || !known)
        onTriggered: {
            if (page.framed) {
                ticking.step();
                return;
            }
            seen.push(frameTime);
            if (seen.length < 40)
                return;
            known = true;
            // Many in a row late would be the computer, not the screen.
            page.framed = seen.sort((a, b) => a - b)[10] > 1 / 80;
        }
    }
    Timer {
        id: ticking
        // Slow things don't need every refresh of a fast screen, and a timer,
        // unlike an animation, doesn't have the page drawn when nothing moved.
        interval: page.light ? 33 : page.width < 900 ? 16 : 11
        repeat: true
        running: page.ticks && (page.light || !page.framed)
        property double last: 0
        property real owed: 0
        property int count: 0
        onTriggered: ticking.step()
        function step(): void {
            const now = Date.now();
            LyricsService.clocked(now - ticking.last);
            const step = Math.max(0, Math.min(0.05, (now - ticking.last) / 1000)) * page.clockRate;
            ticking.last = now;
            ticking.owed += step;
            page.clock += step;
            beats.step(now);
            ground.slide(now);
            if (++ticking.count % 2 && page.width < 900 && !page.light)
                return;
            page.drift = page.clock;
            page.moveStrength = page.heardStrength;
            page.take = Math.min(1, page.take + 2 * ticking.owed / page.takeLength);
            ticking.owed = 0;
        }
    }

    function newShot(index: int): void {
        page.shot = page.shots[Math.floor(Folio.noise(index + 2, 14) * page.shots.length)];
        page.take = -1;
        if (!Appearance.animationsEnabled || page.cameraStrength <= 0) {
            page.take = 0;
            return;
        }
        const from = index < 0 ? page.pos : page.lines[index].time;
        const length = (page.lines[(index < 0 ? page.index : index) + 1]?.time ?? from + 9) - from;
        page.takeLength = Math.max(0.8, Math.min(12, length + 0.3));
    }

    LyricBeats {
        id: beats
        awake: page.visible
        led: page.ticks
        pace: ticking.interval
        strength: ({ off: 0, light: 0.55, strong: 1 })[Config.options?.media?.folioBeats ?? "light"] ?? 0.55
        follow: page.follow || page.acting
        onDrop: page.onDrop()
    }

    // ── Scenes ───────────────────────────────────────────────────────────
    property var front: null

    // A musical pause: before the first line, an empty line, or a long wait
    // after a line has been sung.
    readonly property var nextLine: page.lines[page.index + 1] ?? null
    readonly property bool resting: {
        const line = page.lines[page.index];
        if (!line || !(line.text ?? "").trim())
            return true;
        if (page.wordless)
            return page.pos > line.time + Folio.CARD_STAYS;
        const words = page.wordsFor(page.index);
        if (words.length === 0)
            return true;
        const last = words[words.length - 1];
        const end = last.t + last.d;
        // Judged on the whole gap, so the old line can't come back near its end.
        const gap = (page.nextLine?.time ?? Number.POSITIVE_INFINITY) - end;
        return gap > 5 && page.pos > end + (gap > 8 ? 1.6 : 3);
    }
    property real restFrom: 0
    readonly property real restProgress: page.nextLine && !page.wordless
        ? Math.max(0, Math.min(1, (page.pos - page.restFrom) / Math.max(0.5, page.nextLine.time - page.restFrom))) : -1

    // ── Interludes ───────────────────────────────────────────────────────
    readonly property bool interludes: Config.options?.media?.folioInterludes ?? true
    readonly property string songTitle: host.songTitle ?? ""
    readonly property string songArtist: host.songArtist ?? ""
    readonly property string songArt: host.songArt ?? ""
    readonly property real stageTop: stage.y
    // A long break moves on to another picture now and then, or on a drop.
    readonly property int restPart: page.resting ? Math.floor(Math.max(0, page.pos - page.restFrom) / 10) : 0
    property int restTurns: 0
    // What to show in the pause: "" for only the ring.
    function lookNow(): string {
        if (page.waiting)
            return page.songTitle !== "" ? "title" : "";
        const left = (page.nextLine?.time ?? Number.POSITIVE_INFINITY) - page.pos;
        if ((!page.interludes && !page.wordless) || (left < 3 && !page.front?.look))
            return "";
        // Too close to the singing to start another.
        if (left < 3)
            return page.front.look;
        const opening = page.index < 0 && page.restPart === 0;
        // The whole song, if it is one that may be shown as a tower.
        if (opening && !page.wordless && page.lines.length > 5 && page.songTitle !== ""
                && !(Config.options?.media?.folioDisabledScenes ?? []).includes("tower"))
            return "tower";
        if (opening || page.songArt === "")
            return page.songTitle !== "" ? "title" : "";
        const looks = ["disc", "print", "bars"];
        return looks[(Math.floor(Folio.noise(page.index + 2, 17) * 3) + page.restPart + page.restTurns) % 3];
    }

    // ── From one scene to the next ───────────────────────────────────────
    readonly property bool joins: Appearance.animationsEnabled && (Config.options?.media?.folioJoins ?? true)

    // A scene's shape in stage pixels, whatever its slot is doing.
    function placed(scene: Item, shape: var): var {
        if (!shape)
            return null;
        const a = shape.angle * Math.PI / 180;
        const x = shape.x + shape.w / 2, y = shape.y + shape.h / 2;
        const middle = scene.mapToItem(stage, x, y);
        const beside = scene.mapToItem(stage, x + Math.cos(a) * 100, y + Math.sin(a) * 100);
        const dx = beside.x - middle.x, dy = beside.y - middle.y, k = Math.hypot(dx, dy) / 100;
        return { cx: middle.x, cy: middle.y, w: shape.w * k, h: shape.h * k, angle: Math.atan2(dy, dx) * 180 / Math.PI,
                 radius: shape.radius, ink: shape.ink, alpha: shape.alpha };
    }
    // Stage pixels to page pixels, for the turnover.
    function onPage(shape: var): var {
        return Object.assign({}, shape, { cx: shape.cx + stage.x, cy: shape.cy + stage.y });
    }

    // Which way the next line of the same scene lies.
    readonly property var onward: ({
        steps: { x: 0.62, y: 0.62 }, fold: { x: 0, y: 0.9 }, turn: { x: 1, y: 0 }, headline: { x: 0, y: 1 },
        stamp: { x: 0, y: 1 }, tower: { x: 0, y: -0.7, fades: true }, score: { x: 0.75, y: 0, fades: true }, chant: { x: 1.1, y: 0, along: true },
        cuts: { x: 0, y: 1 }, dial: { turn: 70, about: 1.1 }, depth: { into: 4 }, horizon: { into: 3, alone: true },
        // Their letters come one by one, so it is the last line that has to go, and the
        // way the new one comes.
        rise: { x: 0, y: 1, alone: true }, hail: { x: 0, y: -1, alone: true }, zipper: { x: 1, y: 0, alone: true }, bloom: { into: 2.4, alone: true },
        marbles: { x: -1, y: 0, alone: true }, taffy: { x: 0, y: 1, alone: true }, confetti: { x: 0, y: -1, alone: true }, topple: { turn: -80, about: 1.2, alone: true },
        rainbow: { turn: 70, about: 1.4, alone: true }, hammock: { turn: -60, about: -0.6, alone: true }, tide: { x: 1, y: 0, alone: true },
        slope: { x: 1, y: 0.4, alone: true }, hop: { x: 1, y: 0, alone: true }, breathe: { into: 1.7, alone: true },
        water: { x: 0, y: 1 }, twist: { turn: 75, about: 1.4 }, bubble: { into: 3 }, fluted: { x: 1, y: 0 }, melt: { x: 0, y: -1 }, mosaic: { x: 1, y: 0 }, dots: { into: 3 },
        slits: { x: 0, y: 1 }, bleed: { into: 2.4 }, flag: { x: 1, y: 0 }, trails: { x: 1, y: 0 }, fringe: { x: -1, y: 0 }
    })

    // Send the old scene off and bring the new one in as one movement.
    function join(old: Item, next: Item, kind: string, line: int): void {
        const flips = page.turnedTo !== page.dark;
        // The same scene again, for the next line.
        const again = !!old && !!next && page.front?.kind === kind;
        carrier.cancel();
        cross.finish();
        if (!old || !page.joins || !old.slot) {
            old?.leave();
            page.turn("", null);
            return;
        }
        // The last song goes off to the side and back, and the next one's title
        // comes in over it.
        if (page.changing && next) {
            const way = host.songWay ?? 1;
            old.hold();
            Object.assign(old.slot, { farX: -way * page.width * 0.7, farScale: 0.72, farAlpha: 0 });
            next.slot.farX = way * page.width;
            old.slot.move(520, Easing.InOutQuad, true);
            next.slot.move(760, Easing.OutCubic, false);
            page.turn(way > 0 ? "right" : "left", null);
            return;
        }
        // Into a 3D scene, or out of one.
        if (next && page.cameraStrength > 0 && kind !== "interlude" && page.front?.kind !== "interlude" && (old.spatial || next.spatial) && page.sceneFor(line).drop !== true) {
            old.hold();
            page.turnedTo = page.dark;
            // The last turn may still have been under way.
            if (turnover.visible)
                page.shownDark = turnover.dark;
            turnover.cancel();
            flare.cancel();
            cross.start(old, next, page.front.kind, line, flips, page.hurried(line) ? 380 : page.quickAt(line) > 0.5 ? 560 : 860);
            return;
        }
        // Once more what only faded out and in again: on to its next bit, both of them on
        // one sheet, so that they are never over each other.
        const on = again && !flips && page.sceneFor(line).drop !== true ? page.onward[kind] : undefined;
        if (on) {
            const W = page.width, H = page.height, time = page.hurried(line) ? 300 : page.quickAt(line) > 0.5 ? 440 : 640;
            old.hold();
            if (on.turn) {
                for (const slot of [old.slot, next.slot])
                    Object.assign(slot, { originX: W / 2, originY: H * on.about });
                old.slot.farAngle = -on.turn;
                next.slot.farAngle = on.turn;
                old.slot.farAlpha = 0;
            } else if (on.into) {
                Object.assign(old.slot, { farScale: on.into, farAlpha: 0 });
                Object.assign(next.slot, { farScale: 1 / on.into, farAlpha: 0 });
            } else {
                // A band goes on the way it lies.
                const lean = on.along ? Math.tan((old.departure()?.angle ?? 0) * Math.PI / 180) : 0;
                const x = on.x * W, y = on.y * H + x * lean, left = on.fades ? 0 : 1;
                Object.assign(old.slot, { farX: -x, farY: -y, farAlpha: left });
                Object.assign(next.slot, { farX: x, farY: y, farAlpha: left });
            }
            if (on.alone) {
                old.slot.move(time * 0.6, Easing.InOutQuad, true);
                next.slot.wait(time * 0.25);
            } else {
                old.slot.move(time, Easing.OutQuart, true);
                next.slot.move(time, Easing.OutQuart, false);
            }
            page.turn("", null);
            return;
        }
        // Fast lines. In the scenes made for them a block of the last one flies over
        // to be a strip, a band, a pill or a word of the next, while the lines
        // themselves are thrown over after it, less far the faster it goes: the next
        // line has to be there, whole, before it is sung.
        const hurried = page.hurried(line);
        const rap = Folio.isFast(kind) && Folio.isFast(page.front?.kind);
        if (next && (hurried || rap) && kind !== "interlude") {
            // Strips push the last ones out, a cut is only a cut.
            if (again && ["poster", "cuts"].includes(kind)) {
                if (kind === "poster")
                    old.together = next.together = true;
                old.leave();
                page.turn("", null);
                return;
            }
            const out = page.placed(old, old.departure()), into = page.placed(next, next.arrival());
            // On to the other side of the page, the block swells until it is it.
            if (flips && out) {
                page.turn("grow", page.onPage(out));
                page.fade(old);
                return;
            }
            const carried = out && into && !flips;
            if (carried) {
                carrier.old = old.shapeTone;
                next.awaiting = true;
                carrier.color = next.shapeTone;
                carrier.carry(out, into, hurried ? 210 : 280);
            }
            old.hold();
            if (rap) {
                // After the block, the way it goes.
                const x = carried ? into.cx - out.cx : 0, y = carried ? into.cy - out.cy : 0;
                const side = Folio.noise(line + 3, 19) < 0.5 ? -1 : 1;
                const flat = Math.abs(x) >= Math.abs(y) * 0.6;
                const wayX = flat ? (Math.abs(x) > 8 ? Math.sign(x) : side) : 0, wayY = flat ? 0 : Math.sign(y);
                // Less far when it has to stand still soon.
                const far = hurried ? 0.32 : 0.7;
                Object.assign(old.slot, { farX: wayX * page.width * far, farY: wayY * page.height * far, farAlpha: 0 });
                Object.assign(next.slot, { farX: -wayX * page.width * far, farY: -wayY * page.height * far, farAlpha: 0 });
                old.slot.move(hurried ? 140 : 170, Easing.InQuad, true);
                next.slot.wait(hurried ? 50 : 70);
                next.slot.move(hurried ? 280 : 360, Easing.OutQuint, false);
            } else {
                Object.assign(old.slot, { farY: -page.height * 0.05, farAlpha: 0 });
                Object.assign(next.slot, { farY: carried ? 0 : page.height * 0.06, farAlpha: 0 });
                old.slot.move(110, Easing.OutQuad, true);
                // Set alike, two lines would run into each other.
                if (again && !carried)
                    next.slot.wait(60);
                next.slot.move(260, Easing.OutCubic, false);
            }
            page.turn("grow", { cx: page.width / 2, cy: page.height / 2, w: 0, h: 0, angle: 0, radius: 1 });
            return;
        }
        const from = page.placed(old, old.departure());
        const to = next ? page.placed(next, next.arrival()) : null;

        // The old scene's shape is drawn in the old ink, which is the new paper:
        // it swells until it is the page.
        if (flips && from) {
            const solid = from.ink === 1 && from.alpha === 1;
            page.turn("grow", page.onPage(solid ? from : Object.assign({}, from, { w: 0, h: 0, radius: 1 })));
            page.fade(old);
            return;
        }
        // One shape turns into the other.
        if (from && to) {
            carrier.old = old.shapeTone;
            next.awaiting = true;
            carrier.color = next.shapeTone;
            carrier.carry(from, to, 400);
            page.fade(old);
            return;
        }
        // Scenes whose own exits are the point keep them half the time, and always
        // when they follow themselves: moved about as a whole, two of a kind only
        // get in each other's way.
        const roll = Folio.noise(line + 3, 15);
        if (again) {
            old.leave();
            next.slot.wait(Math.min(240, old.leaveDuration * 0.6));
            page.turn("", null);
            return;
        }
        if (!next || (["slices", "shards", "mobile", "thread"].includes(page.front?.kind) && roll < 0.5)) {
            old.leave();
            next?.slot.wait(old.leaveDuration * 0.6);
            page.turn("", null);
            return;
        }

        const W = page.width, H = page.height;
        const eye = old.gaze();
        const move = ["push", "through", "back", "push", "swing"][Math.floor(Folio.noise(line + 3, 18) * 5)];
        old.hold();
        if (move === "push") {
            // Both on one sheet, which slides on; a new tone comes in with it.
            const way = ["left", "right", "up"][Math.floor(Folio.noise(line + 3, 19) * 3)];
            const x = way === "left" ? -W : way === "right" ? W : 0, y = way === "up" ? H : 0;
            // The turnover's "left" grows from the left edge, so the sheet goes right.
            Object.assign(old.slot, { farX: -x, farY: -y });
            Object.assign(next.slot, { farX: x, farY: y });
            const ease = flips ? Easing.InOutSine : Easing.OutQuint;
            old.slot.move(flips ? turnover.time : 620, ease, true);
            next.slot.move(flips ? turnover.time : 620, ease, false);
            page.turn(way, null);
        } else if (move === "swing") {
            const side = Folio.noise(line + 3, 20) < 0.5 ? -1 : 1;
            for (const slot of [old.slot, next.slot])
                Object.assign(slot, { originX: W / 2 + side * W * 0.75, originY: H * 1.1 });
            old.slot.farAngle = side * 75;
            next.slot.farAngle = -side * 75;
            // At its far end a big one still reaches into the page.
            old.slot.farAlpha = 0;
            old.slot.move(300, Easing.OutQuad, true);
            next.slot.move(620, Easing.OutQuint, false);
            page.turn("", null);
        } else {
            // Into the word just sung, or back out of it.
            const into = move === "through";
            Object.assign(old.slot, { originX: eye.x, originY: eye.y, farScale: into ? 5 : 0.2, farAlpha: 0 });
            Object.assign(next.slot, { originX: eye.x, originY: eye.y, farScale: into ? 0.3 : 3, farAlpha: 0 });
            old.slot.move(420, Easing.InOutCubic, true);
            next.slot.move(560, Easing.OutQuint, false);
            const at = old.mapToItem(stage, eye.x, eye.y);
            page.turn("grow", page.onPage({ cx: at.x, cy: at.y, w: 0, h: 0, angle: 0, radius: 1 }));
        }
    }
    function fade(old: Item): void {
        old.hold();
        old.slot.farAlpha = 0;
        old.slot.move(220, Easing.OutQuad, true);
    }

    property string madeFor: ""
    function sizeNow(): string { return Math.round(stage.width) + "x" + Math.round(stage.height); }

    // A line that has been going for a while when the page gets to it: opened just
    // now, back in sight, or after a jump in the song. Its words would all come in at
    // once, in a hurry; it is set up out of sight and comes up as it is. With hardly
    // any of it left, the page stays empty until the next one.
    readonly property real missed: 0.7
    function lateFor(index: int): bool {
        return !page.wordless && page.pos - (page.lines[index]?.time ?? page.pos) > page.missed;
    }
    function nearlyOver(index: int): bool {
        return page.lateFor(index) && (page.lines[index + 1]?.time ?? Number.POSITIVE_INFINITY) - page.pos < 1.1;
    }

    // `force` makes the current line's scene again.
    function sync(force: bool): void {
        // nextSong() is about to.
        if (page.songDue)
            return;
        const want = page.resting ? -1 : page.index;
        const look = want < 0 ? page.lookNow() : "";
        const front = page.front;
        if (front && front.shownLine === want && front.look === look && !force)
            return;
        if (want >= 0 && !force && front?.scene.accepts(want) && want === front.shownLine + 1) {
            front.scene.add(want, page.wordsFor(want));
            front.shownLine = want;
            page.newShot(want);
            return;
        }
        const old = front?.scene ?? null;
        const late = want >= 0 && page.lateFor(want);
        if (late && page.nearlyOver(want)) {
            old?.leave();
            page.front = null;
            page.turn("", null);
            return;
        }
        if ((want < 0 && look === "") || stage.width <= 0 || stage.height <= 0) {
            page.join(old, null, "", want);
            page.front = null;
            return;
        }
        if (want >= 0)
            page.decide(want);
        const kind = want < 0 ? "interlude" : page.sceneFor(want).scene;
        const component = want < 0 ? interludeScene : page.componentFor(kind);
        // Quiet passages are set smaller.
        const size = want >= 0 && page.hearing ? 0.84 + 0.16 * Math.min(1, beats.energy / 0.6) : 1;
        const ready = page.spare;
        page.spare = null;
        page.madeFor = page.sizeNow();
        if (ready && !force && !late && ready.line === want && ready.kind === kind && ready.dark === page.dark) {
            // Not quite done yet, on a slow computer.
            if (!ready.scene) {
                ready.making.forceCompletion();
                ready.scene = ready.making.object;
            }
            ready.slot.size = size;
            ready.slot.visible = true;
            page.newShot(want);
            page.join(old, ready.scene, kind, want);
            page.front = { scene: ready.scene, shownLine: want, kind: kind, look: "" };
            return;
        }
        page.discard(ready);
        const slot = slotComponent.createObject(stage, { page: page, size: size });
        const settings = { page: page, lineIndex: Math.max(0, want), words: want < 0 ? [] : page.wordsFor(want), dark: page.dark, slot: slot };
        if (component === worldScene)
            settings.headline = kind === "headline";
        if (component === serifScene)
            settings.device = kind;
        if (Folio.engineOf(kind))
            settings.kind = kind;
        if (component === interludeScene)
            Object.assign(settings, { look: look, delay: page.changing && old ? 120 : 0 });
        page.newShot(want);
        const next = component.createObject(slot.body, settings);
        if (late) {
            // One after the other, without a join: that is for lines that follow on.
            carrier.cancel();
            cross.finish();
            old?.leave();
            slot.wait(Folio.engineOf(kind) ? 160 : 420);
            page.turn("", null);
        } else {
            page.join(old, next, kind, want);
        }
        page.front = { scene: next, shownLine: want, kind: kind, look: look };
    }
    // What was put off for later may come when the page has been taken down, and with
    // it what it is made of.
    function resync(): void {
        if (!page.dropSpare)
            return;
        page.sync(false);
    }

    // Of all the scenes only the one on the page exists, the last one until it has
    // gone, and for a moment the next: made just before its line, while nothing
    // else is starting, so that it is there at once.
    property var spare: null
    readonly property bool soon: page.nextLine !== null && page.nextLine.time - page.pos < 1.3
    onSoonChanged: if (page.soon) prepare.restart()
    Timer { id: prepare; interval: 60; onTriggered: page.makeSpare() }
    function discard(spare: var): void {
        spare?.making.forceCompletion();
        spare?.slot.destroy();
    }
    function dropSpare(): void {
        page.discard(page.spare);
        page.spare = null;
    }
    function makeSpare(): void {
        const line = page.index + 1;
        if (page.spare?.line === line || page.songDue || !page.soon || stage.width <= 0 || !(page.lines[line]?.text ?? "").trim())
            return;
        page.dropSpare();
        // Now, so that the scene made here is the one that is shown.
        page.decide(line);
        const kind = page.sceneFor(line).scene;
        // The others move from the moment they are made.
        if (!Folio.engineOf(kind))
            return;
        const slot = slotComponent.createObject(stage, { page: page, visible: false });
        // Piece by piece, in what is left of each frame, so that nothing on the page
        // stops for it.
        const dark = page.toneAt(line), making = page.componentFor(kind).incubateObject(slot.body, {
            page: page, lineIndex: line, words: page.wordsFor(line), dark: dark, slot: slot, kind: kind
        }, Qt.Asynchronous);
        const spare = { line: line, kind: kind, slot: slot, dark: dark, making: making, scene: making.status === Component.Ready ? making.object : null };
        making.onStatusChanged = status => { if (status === Component.Ready) spare.scene = making.object; };
        page.spare = spare;
    }
    function componentFor(kind: string): var {
        return ({ stage: stageScene, space: kitScene, letters: lettersScene, lens: lensScene })[Folio.engineOf(kind)] ?? page.sceneTypes[kind] ?? serifScene;
    }
    // The next song: its title first, whatever the page was doing.
    property bool songDue: false
    property string lastTitle: ""
    property bool changing: false
    function nextSong(): void {
        if (!page.dropSpare)
            return;
        page.songDue = false;
        page.live = ({});
        page.decided = ({});
        page.dropSpare();
        page.restFrom = 0;
        page.changing = true;
        page.planned = page.allWords();
        page.sync(true);
        page.changing = false;
    }
    onSongTitleChanged: {
        const first = page.lastTitle === "";
        if (page.songTitle === "")
            return;
        page.lastTitle = page.songTitle;
        // The page has only just opened, on a song that was playing already.
        if (first) {
            Qt.callLater(page.resync);
            return;
        }
        page.songDue = true;
        page.between = true;
        moved.restart();
        Qt.callLater(page.nextSong);
    }
    property string planned: ""
    function allWords(): string {
        return page.lines.map(line => line.text).join("\n");
    }
    function replan(): void {
        if (!page.dropSpare)
            return;
        if (page.songDue)
            return;
        page.dropSpare();
        // The same words once more, with a line of them up: it stays, and so does
        // the scene that the lines after it were given.
        const front = page.front, words = page.allWords();
        const same = words === page.planned && front && front.shownLine >= 0 && front.shownLine === page.index
            && front.kind === page.sceneFor(page.index).scene;
        page.planned = words;
        if (same)
            return;
        page.live = ({});
        page.decided = ({});
        // The song's title can stay up while its lyrics come in.
        if (page.front?.look && page.resting && page.lookNow() === page.front.look) {
            page.turn("", null);
            return;
        }
        page.sync(true);
    }
    // Set the page again from scratch, for a new size or setting.
    function rebuild(): void {
        if (!page.dropSpare)
            return;
        carrier.cancel();
        cross.finish();
        page.dropSpare();
        page.front?.scene.remove();
        page.front = null;
        page.turn("", null);
        page.sync(false);
    }

    onIndexChanged: {
        Qt.callLater(page.resync);
        // Short lines: the one after is due already.
        prepare.restart();
    }
    onRestPartChanged: Qt.callLater(page.resync)
    onRestTurnsChanged: Qt.callLater(page.resync)
    onSongArtChanged: Qt.callLater(page.resync)
    onRestingChanged: {
        if (page.resting)
            page.restFrom = page.pos;
        Qt.callLater(page.resync);
    }
    // Later, not here: `dark` may be reading the plan at this very moment.
    onPlanChanged: Qt.callLater(page.replan)
    onLinesChanged: beats.forget()
    // Being told of these for the first time, as the page is made, is no change.
    property bool made: false
    onToneChanged: if (page.made) Qt.callLater(page.rebuild)
    onActingChanged: if (page.made) Qt.callLater(page.rebuild)
    // It is only known a moment after the page opens, or with another cover; the lines
    // to come take it up. Only when it is switched on or off is the page set again.
    onAccentChanged: if (switched.running && !page.front?.look) Qt.callLater(page.rebuild)
    onAccentedChanged: if (page.made) switched.restart()
    Timer { id: switched; interval: 1000 }
    Component.onCompleted: {
        page.shownDark = page.dark;
        page.turnedTo = page.dark;
        // Opened in the middle of a break.
        if (page.resting && page.index >= 0)
            page.restFrom = page.pos;
        page.planned = page.allWords();
        page.sync(false);
        page.made = true;
    }

    Component { id: slotComponent; FolioSlot {} }
    Component { id: interludeScene; FolioInterlude {} }
    Component { id: stageScene; FolioStage {} }
    Component { id: kitScene; FolioKit {} }
    Component { id: lettersScene; FolioLetters {} }
    Component { id: lensScene; FolioLens {} }
    Component { id: worldScene; FolioWorld {} }
    Component { id: serifScene; FolioSerif {} }
    Component { id: threadScene; FolioThread {} }
    Component { id: dialScene; FolioDial {} }
    Component { id: driftScene; FolioDrift {} }
    Component { id: slicesScene; FolioSlices {} }
    Component { id: depthScene; FolioDepth {} }
    Component { id: shardsScene; FolioShards {} }
    Component { id: stepsScene; FolioSteps {} }
    Component { id: chantScene; FolioChant {} }
    Component { id: foldScene; FolioFold {} }
    Component { id: mobileScene; FolioMobile {} }
    Component { id: stampScene; FolioStamp {} }
    Component { id: blockScene; FolioBlock {} }
    Component { id: flightScene; FolioFlight {} }
    Component { id: horizonScene; FolioHorizon {} }
    Component { id: spiralScene; FolioSpiral {} }
    Component { id: solidScene; FolioSolid {} }
    Component { id: towerScene; FolioTower {} }
    Component { id: facetsScene; FolioFacets {} }
    Component { id: scoreScene; FolioScore {} }
    Component { id: stretchScene; FolioStretch {} }
    Component { id: boardScene; FolioBoard {} }
    Component { id: ribbonScene; FolioRibbon {} }
    Component { id: tossScene; FolioToss {} }
    Component { id: drumScene; FolioDrum {} }
    Component { id: markerScene; FolioMarker {} }
    Component { id: pressScene; FolioPress {} }
    Component { id: bricksScene; FolioBricks {} }
    Component { id: rushScene; FolioRush {} }
    Component { id: posterScene; FolioPoster {} }
    Component { id: cutsScene; FolioCuts {} }
    // Blade, Ring and Label share FolioSerif.
    readonly property var sceneTypes: ({
        turn: worldScene, headline: worldScene, thread: threadScene, dial: dialScene,
        drift: driftScene, slices: slicesScene, depth: depthScene, shards: shardsScene,
        steps: stepsScene, chant: chantScene, fold: foldScene, mobile: mobileScene, stamp: stampScene,
        block: blockScene, flight: flightScene, horizon: horizonScene, spiral: spiralScene, solid: solidScene,
        tower: towerScene, facets: facetsScene, score: scoreScene, stretch: stretchScene, board: boardScene, ribbon: ribbonScene, toss: tossScene,
        drum: drumScene, marker: markerScene, press: pressScene, bricks: bricksScene, rush: rushScene,
        poster: posterScene, cuts: cutsScene
    })

    // Kept clear of whatever the host lays over the page.
    Item {
        id: stage
        anchors.fill: parent
        anchors.topMargin: page.host.pageTopInset ?? 0
        anchors.bottomMargin: page.host.pageBottomInset ?? 0
        // Where the camera is; see newShot().
        readonly property real strength: page.moveStrength
        scale: 1 + 0.045 * strength * (page.shot.from + (page.shot.to - page.shot.from) * (page.take + 1) / 2)
            + 0.02 * beats.pulse + 0.05 * page.tension + 0.1 * page.punch
        rotation: page.shot.roll * page.take * 0.9 * strength
        transform: Translate {
            // A build-up shivers.
            x: page.shot.x * page.take * stage.width * 0.018 * stage.strength
                + Math.sin(page.clock * 43) * page.tension * stage.height * 0.003
                + Math.sin(page.jolt * 40) * page.jolt * stage.height * 0.009
            y: page.shot.y * page.take * stage.height * -0.02 * stage.strength
        }
        onWidthChanged: resettle.restart()
        onHeightChanged: resettle.restart()
        Timer {
            id: resettle
            interval: 120
            // It gets its size while the page is still being made; nothing is made twice for that.
            onTriggered: if (!page.front || page.madeFor !== page.sizeNow()) page.rebuild()
        }

        FolioCarrier {
            id: carrier
            onLanded: if (page.front) page.front.scene.awaiting = false
        }
        FolioCross {
            id: cross
            anchors.fill: parent
            page: page
            onDone: flipped => { if (flipped) page.shownDark = page.turnedTo; }
        }
    }

    // In a short pause a ring closes until the singing starts again.
    Shape {
        id: wait
        readonly property real r: Math.min(stage.width, stage.height) * 0.09
        readonly property real t: Math.max(0, page.restProgress)
        x: stage.x + stage.width / 2
        y: stage.y + stage.height / 2
        opacity: page.resting && page.nextLine && !page.front ? 1 : 0
        visible: opacity > 0
        preferredRendererType: Shape.CurveRenderer
        Behavior on opacity { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 300 } }

        ShapePath {
            strokeColor: Qt.alpha(page.ink, 0.22)
            strokeWidth: 1
            fillColor: "transparent"
            PathAngleArc { radiusX: wait.r; radiusY: wait.r; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeColor: page.ink
            strokeWidth: Math.max(2, wait.r * 0.12)
            fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            PathAngleArc { radiusX: wait.r; radiusY: wait.r; startAngle: -90; sweepAngle: 360 * wait.t }
        }
    }

    // ── Finish ───────────────────────────────────────────────────────────
    // For a computer that is slow; see LyricsService. Thirty steps a second instead
    // of sixty to ninety, no blur on fast moves, and the 3D scenes without their
    // trimmings.
    readonly property bool light: LyricsService.light
    readonly property bool blurring: Appearance.animationsEnabled && !page.light && page.cameraStrength > 0
        && (Config.options?.media?.folioBlur ?? true)

    // Grain over everything, so ink and paper look printed on the same sheet.
    ShaderEffect {
        anchors.fill: parent
        visible: (Config.options?.media?.folioGrain ?? true) && LyricsService.lightLevel < 2
        fragmentShader: "folio/grain.qsb"
        property size size: Qt.size(width, height)
        property real speck: Math.max(1, Math.min(width, height) / 620)
        property real strength: page.shownDark ? 0.15 : 0.17
        // A new set of specks eight times a second, like film.
        property real seed: Math.floor(page.clock * 8) % 64
        property var tile: ShaderEffectSource {
            sourceItem: ShaderEffect { width: 512; height: 512; fragmentShader: "folio/tooth.qsb" }
            textureSize: Qt.size(512, 512)
            wrapMode: ShaderEffectSource.Repeat
            live: false
            visible: false
        }
    }
}
