pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects as GE
import "../common"
import "../services"
import "lyricsProfiles.js" as LyricsProfiles
import "lyricsWords.js" as LyricsWords

Item {
    id: root

    property color textColor: Appearance.zzzEverywhere ? Appearance.zzz.inkMuted : Appearance.inirEverywhere ? Appearance.inir.colTextSecondary : Appearance.colors.colSubtext
    property color activeColor: Appearance.zzzEverywhere ? Appearance.zzz.ink : Appearance.inirEverywhere ? Appearance.inir.colText : Appearance.colors.colOnLayer0
    property color indicatorColor: Appearance.colors.colPrimaryContainer
    property int textAlignment: Text.AlignHCenter
    property int lineSpacing: 12

    property int baseSize: Appearance.font.pixelSize.normal
    // Multiplies every lyric size, sheet and lyric-edit alike, so a host can let
    // the reader size the text.
    property real sizeScale: 1.0
    // Ceiling for the lyric-edit stage, in pixels. It sizes type from the stage
    // height, which on a full screen lands far past the glyph cache's clean
    // range and frays thin strokes. 0 leaves it uncapped.
    property real kineticMaxSize: 0
    property real activeScale: 1.18

    // ── Style profile ───────────────────────────────────────────────────────
    // The look of the sheet comes from a named profile (lyricsProfiles.js), so
    // restyling is a matter of picking another one — or describing a "custom"
    // one in the config. The theme profile reproduces the original look.
    readonly property var style: LyricsProfiles.resolve(
        curtain.name || curtain.wanted,
        Config.options?.media?.lyricsCustomStyle ?? ({}))

    StyleCurtain { id: curtain }

    // Display faces ship with the shell, so a profile never silently falls back
    // to whatever serif or script the system happens to have.
    readonly property string _fontDir: Qt.resolvedUrl("../assets/fonts/lyrics/")
    FontLoader { id: fontHeavy; source: root._fontDir + "ArchivoBlack-Regular.ttf" }
    FontLoader { id: fontSerif; source: root._fontDir + "PlayfairDisplay.ttf" }
    FontLoader { id: fontScript; source: root._fontDir + "GreatVibes-Regular.ttf" }
    FontLoader { id: fontBrush; source: root._fontDir + "KaushanScript-Regular.ttf" }
    FontLoader { id: fontSignature; source: root._fontDir + "Yellowtail-Regular.ttf" }
    FontLoader { id: fontPoster; source: root._fontDir + "Anton-Regular.ttf" }
    FontLoader { id: fontGothic; source: root._fontDir + "PirataOne-Regular.ttf" }
    FontLoader { id: fontRetro; source: root._fontDir + "Monoton-Regular.ttf" }
    FontLoader { id: fontComic; source: root._fontDir + "Bangers-Regular.ttf" }
    FontLoader { id: fontMarker; source: root._fontDir + "PermanentMarker-Regular.ttf" }

    function styleFont(key: string): string {
        const loader = key === "heavy" ? fontHeavy
            : key === "serif" ? fontSerif
            : key === "script" ? fontScript
            : key === "brush" ? fontBrush
            : key === "signature" ? fontSignature
            : key === "poster" ? fontPoster
            : key === "gothic" ? fontGothic
            : key === "retro" ? fontRetro
            : key === "comic" ? fontComic
            : key === "marker" ? fontMarker
            : null;
        return (loader && loader.status === FontLoader.Ready) ? loader.name : Appearance.font.family.main;
    }
    function styleColor(value: var): color {
        if (!value || value === "theme")
            return root.activeColor;
        if (value === "themeText")
            return root.textColor;
        return value;
    }

    readonly property string lineFont: root.styleFont(root.style.line?.font ?? "theme")
    readonly property bool lineUppercase: root.style.line?.uppercase ?? false
    readonly property real lineLetterSpacing: root.style.line?.spacing ?? 0
    readonly property int lineWeight: root.style.line?.weight ?? 700
    readonly property color sungColor: root.styleColor(root.style.fill)
    readonly property color restColor: root.styleColor(root.style.rest ?? "themeText")
    readonly property real restAlpha: root.style.restAlpha ?? 0.28
    // Upcoming words on the line being sung. Glow-heavy profiles need these far
    // brighter than the resting lines, or the halo drowns them.
    readonly property real activeRestAlpha: root.style.activeRestAlpha ?? -1
    // White would vanish on a light card, where the ink is dark.
    readonly property color singingColor: ColorUtils.isDark(root.sungColor) ? root.sungColor
        : root.styleColor(root.style.singing?.color ?? "#ffffff")
    // Words of the active line that are still to be sung.
    readonly property color waitingColor: Qt.rgba(root.restColor.r, root.restColor.g, root.restColor.b,
        root.activeRestAlpha >= 0 ? root.activeRestAlpha : 0.55)
    // Lines fade with their distance from the one being sung; what is coming is
    // worth more than what has been.
    function lineOpacity(distance: int, past: bool): real {
        const steps = past ? [1, 0.34, 0.24, 0.18, 0.14] : [1, 0.42, 0.34, 0.26, 0.18];
        return steps[Math.min(distance, 4)];
    }
    readonly property var glowStyle: root.style.glow ?? null
    readonly property color glowColor: root.styleColor(root.glowStyle?.color ?? "theme")
    readonly property bool outlineEcho: root.style.echo === "outline"
    // Folio swaps the scrolling sheet for a page it draws itself.
    readonly property bool paged: root.style.mode === "page"
    // Whether the lyrics fill the whole area instead of scrolling as a sheet:
    // the lyric-edit mode (KineticLyrics) or a page (FolioLyrics).
    readonly property bool kinetic: root.style.mode === "kinetic" || root.paged
    // Room a page keeps clear at its edges, for controls laid over it.
    property real pageTopInset: 0
    property real pageBottomInset: 0
    // The song, for a page's title card and printed cover. Hosts that have the
    // cover as a local file pass it in.
    property string songTitle: MprisController.activePlayer?.trackTitle ?? ""
    property string songArtist: MprisController.activePlayer?.trackArtist ?? ""
    property string songArt: ""
    // 1 when the next song comes in from the right, -1 from the left.
    property int songWay: 1
    // The page's two tones right now, for those controls to match.
    readonly property color pageInk: stageLoader.item?.ink ?? root._keptInk ?? root.activeColor
    readonly property color pagePaper: stageLoader.item?.paper ?? root._keptPaper ?? "transparent"
    // Set while something else covers this: a hidden page has the window drawn anew
    // with every step it takes all the same, so it is taken down. The tones stay.
    property bool covered: false
    property var _keptInk: null
    property var _keptPaper: null
    onCoveredChanged: {
        root._keptInk = root.covered ? root.pageInk : null;
        root._keptPaper = root.covered ? root.pagePaper : null;
        root._down = root.covered;
    }
    // After the tones have been noted.
    property bool _down: false
    readonly property var lineGlowStyle: root.style.lineGlow ?? null
    // Display faces read smaller than the UI font at the same pixel size (script
    // x-heights are tiny, poster capitals want room), so a profile sets its scale.
    readonly property real styleSize: root.style.size ?? 1.0
    readonly property color lineGlowColor: {
        const c = root.styleColor(root.lineGlowStyle?.color ?? "theme");
        return Qt.rgba(c.r, c.g, c.b, root.lineGlowStyle?.strength ?? 0.6);
    }
    readonly property var stageStyle: root.style.stage ?? null
    // One word a line, the one leaned on longest: a new one for every word sung
    // flickered behind the text too fast to be read or ignored.
    readonly property string stageWord: {
        if (!root.stageStyle)
            return "";
        let best = "";
        let bestScore = -1;
        for (const word of LyricsWords.wordsFor(LyricsService.lyricsLines, LyricsService.activeIndex)) {
            const plain = word.text.replace(/[.,!?;:"“”()\[\]]/g, "").trim();
            const score = plain.length < 3 ? 0 : word.d * 2 + plain.length * 0.04;
            if (plain !== "" && score > bestScore) {
                bestScore = score;
                best = plain;
            }
        }
        return best;
    }

    // Script faces ship a single weight; asking for Bold makes Qt fake it, which
    // smears calligraphy.
    readonly property bool themeFont: (root.style.line?.font ?? "theme") === "theme"
    function lineWeightFor(active: bool): int {
        // One weight for all: a line that turned bold would push its words aside.
        return root.themeFont ? Font.Bold : root.lineWeight;
    }
    property int falloff: 5
    property bool showPlaceholder: true

    implicitWidth: 160
    implicitHeight: 72

    readonly property int activeIndex: LyricsService.activeIndex
    readonly property bool hasLyrics: LyricsService.status === "ok" && LyricsService.lyricsLines.length > 0
    // A page is up without lyrics too: with the song's title while they are looked
    // for, and with a show of its own if there are none.
    readonly property bool pageUp: root.paged && (root.hasLyrics || (root.songTitle !== "" && LyricsService.status !== "no_info"))
    readonly property bool wordless: root.pageUp && !root.hasLyrics
        && (LyricsService.status === "not_found" || LyricsService.status === "error")
    // It needs the time all the same.
    readonly property bool _follows: root.visible && root.pageUp && !root.hasLyrics
    property bool _following: false
    function syncFollowing(on: bool): void {
        if (on === root._following)
            return;
        root._following = on;
        LyricsService.followers += on ? 1 : -1;
    }
    on_FollowsChanged: root.syncFollowing(root._follows)
    property bool _subscribed: false

    function syncSubscription(): void {
        const shouldSubscribe = root.visible;
        if (shouldSubscribe === root._subscribed)
            return;

        root._subscribed = shouldSubscribe;
        if (shouldSubscribe)
            LyricsService.subscribe();
        else
            LyricsService.unsubscribe();
    }

    onVisibleChanged: root.syncSubscription()
    Component.onCompleted: {
        root.syncSubscription();
        root.syncFollowing(root._follows);
    }
    Component.onDestruction: {
        root.syncFollowing(false);
        if (root._subscribed) {
            root._subscribed = false;
            LyricsService.unsubscribe();
        }
    }

    Item {
        id: placeholder
        anchors.fill: parent
        opacity: (root.hasLyrics || root.pageUp || !root.showPlaceholder) ? 0 : 1
        visible: opacity > 0

        Behavior on opacity {
            enabled: Appearance.animationsEnabled
            NumberAnimation {
                duration: Appearance.animation.elementMoveFast.duration
                easing.type: Appearance.animation.elementMoveFast.type
                easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
            }
        }

        readonly property bool isLoading: LyricsService.status === "loading" || LyricsService.status === "idle"
        readonly property bool isNoTrack: LyricsService.status === "no_info"

        ColumnLayout {
            anchors.centerIn: parent
            width: Math.min(parent.width, 260)
            spacing: 10

            MaterialLoadingIndicator {
                Layout.alignment: Qt.AlignHCenter
                visible: placeholder.isLoading
                loading: visible
                color: root.indicatorColor
                implicitSize: 30
            }

            MaterialSymbol {
                Layout.alignment: Qt.AlignHCenter
                visible: !placeholder.isLoading
                text: placeholder.isNoTrack ? "music_off" : "lyrics"
                iconSize: 28
                color: ColorUtils.applyAlpha(root.restColor, 0.55)
            }

            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: ColorUtils.applyAlpha(root.restColor, 0.85)
                text: placeholder.isLoading ? Translation.tr("Looking for lyrics")
                    : placeholder.isNoTrack ? Translation.tr("Nothing playing")
                    : Translation.tr("No synced lyrics for this track")
            }
        }
    }

    function splitIntoLines(str: string, maxW: real, pixelSz: real, measure: var): var {
        if (!str || str.length === 0)
            return ["♪"];
        const words = str.split(/\s+/);
        if (words.length <= 1)
            return [str];

        // Safe width per character for bold/demibold proportional typography
        const charW = Math.max(7.5, pixelSz * 0.64);
        const maxCharsPerLine = Math.max(12, Math.floor(maxW / charW));

        const lines = [];
        let currentLine = words[0];

        for (let i = 1; i < words.length; i++) {
            const word = words[i];
            const candidate = currentLine + " " + word;
            // Measured width when the caller can measure; the character estimate
            // otherwise.
            const fits = typeof measure === "function"
                ? measure(candidate) <= maxW
                : candidate.length <= maxCharsPerLine;
            if (fits) {
                currentLine = candidate;
            } else {
                lines.push(currentLine);
                currentLine = word;
            }
        }
        if (currentLine.length > 0)
            lines.push(currentLine);
        return lines;
    }

    function getSublineWeights(lines: var): var {
        if (!lines || lines.length === 0)
            return [];
        let totalChars = 0;
        for (let i = 0; i < lines.length; i++) {
            totalChars += Math.max(1, lines[i].length);
        }
        const ranges = [];
        let accum = 0;
        for (let i = 0; i < lines.length; i++) {
            const len = Math.max(1, lines[i].length);
            const start = accum / totalChars;
            accum += len;
            const end = accum / totalChars;
            ranges.push({ start: start, end: end });
        }
        return ranges;
    }

    Loader {
        id: stageLoader
        anchors.fill: parent
        active: root.kinetic && (root.hasLyrics || root.pageUp) && !root._down
        visible: active
        opacity: curtain.shown
        scale: 0.96 + 0.04 * curtain.shown
        sourceComponent: root.paged ? folioComponent : kineticComponent
    }
    Component { id: kineticComponent; KineticLyrics { host: root } }
    Component { id: folioComponent; FolioLyrics { host: root } }

    Item {
        id: viewport
        anchors.fill: parent
        clip: true
        opacity: root.hasLyrics && !root.kinetic ? curtain.shown : 0
        visible: opacity > 0

        Behavior on opacity {
            enabled: Appearance.animationsEnabled && !curtain.changing
            NumberAnimation {
                duration: Appearance.animation.elementMoveFast.duration
                easing.type: Appearance.animation.elementMoveFast.type
                easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
            }
        }

        // Apple Music top and bottom edge gradient fade mask
        layer.enabled: true
        layer.effect: GE.OpacityMask {
            maskSource: Rectangle {
                width: viewport.width
                height: viewport.height
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.00; color: "transparent" }
                    GradientStop { position: 0.16; color: "black" }
                    GradientStop { position: 0.84; color: "black" }
                    GradientStop { position: 1.00; color: "transparent" }
                }
            }
        }

        property bool isUserScrolling: false
        property real manualScrollY: 0

        Timer {
            id: resyncTimer
            interval: 2000
            repeat: false
            onTriggered: {
                viewport.gliding = true;
                viewport.isUserScrolling = false;
                glideDone.restart();
            }
        }
        // The sheet moves as one after a scroll by hand; from line to line each
        // row moves by itself, see carry.
        property bool gliding: false
        Timer { id: glideDone; interval: 420; onTriggered: viewport.gliding = false }

        function handleUserScroll(deltaY: real): void {
            if (!root.hasLyrics)
                return;
            if (!viewport.isUserScrolling) {
                viewport.isUserScrolling = true;
                viewport.manualScrollY = lyricColumn.y;
            }
            const maxAllowedY = Math.round(viewport.height / 2 + 30);
            const minAllowedY = Math.min(maxAllowedY, Math.round(viewport.height / 2 - lyricColumn.height - 30));
            viewport.manualScrollY = Math.max(minAllowedY, Math.min(maxAllowedY, viewport.manualScrollY + deltaY * 0.7));
            resyncTimer.restart();
        }

        // ── Stage ─────────────────────────────────────────────────────────
        // Poster-style decorations built from the word being sung: a giant faded
        // copy behind everything, and a calligraphic copy over it. Both sit
        // behind the lines, so they colour the sheet without covering a lyric.
        Item {
            id: stage
            anchors.fill: parent
            z: -1
            visible: !!root.stageStyle && shownWord.length > 0

            property string shownWord: ""
            property int turn: 0
            readonly property var giantStyle: root.stageStyle?.giant ?? null
            readonly property var accentStyle: root.stageStyle?.accent ?? null

            // Words change by dipping out and swelling back in, not by snapping.
            Connections {
                target: root
                function onStageWordChanged(): void {
                    if (root.stageWord !== "")
                        stage.turn++;
                    if (!Appearance.animationsEnabled) {
                        stage.shownWord = root.stageWord;
                        return;
                    }
                    wordSwap.restart();
                }
            }
            SequentialAnimation {
                id: wordSwap
                NumberAnimation { target: stageWords; property: "opacity"; to: 0; duration: 90; easing.type: Easing.InQuad }
                ScriptAction { script: stage.shownWord = root.stageWord }
                ParallelAnimation {
                    NumberAnimation { target: stageWords; property: "opacity"; to: 1; duration: 240; easing.type: Easing.OutCubic }
                    NumberAnimation { target: stageWords; property: "scale"; from: 0.92; to: 1; duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
                }
            }

            // The giant word: the old one sinks away as the new one comes up, and
            // whichever is up creeps closer while its line is sung.
            Repeater {
                model: stage.giantStyle ? 2 : 0
                delegate: StyledText {
                    id: giant
                    required property int index
                    readonly property bool up: stage.turn % 2 === giant.index
                    property string word: ""
                    function take(): void {
                        if (giant.up && root.stageWord !== "")
                            giant.word = root.stageWord;
                    }
                    onUpChanged: {
                        giant.take();
                        if (giant.up)
                            creep.restart();
                    }
                    Component.onCompleted: giant.take()
                    anchors.centerIn: parent
                    width: parent.width - 16
                    horizontalAlignment: Text.AlignHCenter
                    text: giant.word
                    renderType: Text.QtRendering
                    font.family: root.styleFont(stage.giantStyle?.font ?? "serif")
                    font.weight: stage.giantStyle?.weight ?? 800
                    font.capitalization: (stage.giantStyle?.uppercase ?? true) ? Font.AllUppercase : Font.MixedCase
                    fontSizeMode: Text.HorizontalFit
                    font.pixelSize: Math.round(parent.height * 0.6)
                    minimumPixelSize: 24
                    color: root.styleColor(stage.giantStyle?.color ?? "theme")
                    opacity: giant.up && root.stageWord !== "" ? (stage.giantStyle?.opacity ?? 0.1) : 0
                    Behavior on opacity {
                        enabled: Appearance.animationsEnabled
                        NumberAnimation { duration: 520; easing.type: Easing.InOutQuad }
                    }
                    NumberAnimation on scale {
                        id: creep
                        running: false
                        from: 0.94; to: 1.03
                        duration: 4200
                        easing.type: Easing.OutQuad
                    }
                }
            }

            Item {
                id: stageWords
                anchors.fill: parent

                StyledText {
                    visible: !!stage.accentStyle
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: Math.round(parent.height * (stage.accentStyle?.offset ?? 0.12))
                    width: parent.width * 0.8
                    horizontalAlignment: Text.AlignHCenter
                    // Script reads as handwriting in lower case, the way the
                    // "baby" over "BABY" reference is set.
                    text: stage.shownWord.toLowerCase()
                    renderType: Text.QtRendering
                    font.family: root.styleFont(stage.accentStyle?.font ?? "script")
                    font.weight: Font.Normal
                    fontSizeMode: Text.HorizontalFit
                    font.pixelSize: Math.round(parent.height * (stage.accentStyle?.size ?? 0.3))
                    minimumPixelSize: 18
                    rotation: -6
                    color: root.styleColor(stage.accentStyle?.color ?? "theme")
                    opacity: stage.accentStyle?.opacity ?? 0.8
                    layer.enabled: !!stage.accentStyle?.glow && Appearance.effectsEnabled
                    layer.effect: GE.Glow {
                        radius: stage.accentStyle?.glow?.radius ?? 12
                        samples: 1 + 2 * Math.ceil(stage.accentStyle?.glow?.radius ?? 12)
                        spread: 0.0
                        color: root.styleColor(stage.accentStyle?.glow?.color ?? "theme")
                        transparentBorder: true
                    }
                }
            }
        }

        WheelHandler {
            target: null
            onWheel: event => {
                viewport.handleUserScroll(event.angleDelta.y);
            }
        }

        Column {
            id: lyricColumn
            width: Math.max(120, Math.floor((viewport.width - 24) / Math.max(1, root.activeScale)))
            x: root.textAlignment === Text.AlignHCenter
                ? Math.round((viewport.width - width) / 2)
                : root.textAlignment === Text.AlignRight
                    ? viewport.width - width - 12
                    : 12
            spacing: root.lineSpacing

            readonly property real syncedTargetY: {
                const count = lyricRepeater.count;
                if (count === 0)
                    return 0;
                const item = lyricRepeater.itemAt(Math.max(0, Math.min(root.activeIndex, count - 1)));
                if (!item)
                    return 0;
                return Math.round(viewport.height / 2 - (item.y + item.height / 2));
            }

            y: viewport.isUserScrolling ? viewport.manualScrollY : lyricColumn.syncedTargetY

            // On to the next line: the sheet jumps, every row near by is held where
            // it was, and they let go one after another, the front ones first, so
            // the rows follow each other up on a spring and never run together.
            property real _lastY: 0
            property int _lastIndex: -1
            onSyncedTargetYChanged: {
                const by = lyricColumn._lastY - lyricColumn.syncedTargetY;
                const moved = root.activeIndex !== lyricColumn._lastIndex && lyricColumn._lastIndex >= 0;
                lyricColumn._lastY = lyricColumn.syncedTargetY;
                lyricColumn._lastIndex = root.activeIndex;
                if (!moved || !root.visible || !Appearance.animationsEnabled || viewport.isUserScrolling
                        || viewport.gliding || Math.abs(by) > viewport.height)
                    return;
                const reach = 8;
                const first = Math.max(0, root.activeIndex - reach);
                const last = Math.min(lyricRepeater.count - 1, root.activeIndex + reach);
                for (let i = first; i <= last; i++) {
                    const row = by > 0 ? i - root.activeIndex + 1 : root.activeIndex + 1 - i;
                    lyricRepeater.itemAt(i)?.carry(by, Math.max(0, Math.min(6, row)) * 38);
                }
            }

            Behavior on y {
                enabled: Appearance.animationsEnabled && (viewport.isUserScrolling || viewport.gliding)
                NumberAnimation {
                    duration: 380
                    easing.type: Easing.OutCubic
                }
            }

            Repeater {
                id: lyricRepeater
                // Not built while a stage has the lyrics.
                model: !root._down && (viewport.visible || !root.kinetic) ? LyricsService.lyricsLines : []

                delegate: Item {
                    id: lyricLineItem
                    required property int index
                    required property var modelData

                    property real carried: 0
                    transform: Translate { y: lyricLineItem.carried }
                    function carry(by: real, wait: int): void {
                        letGo.stop();
                        lyricLineItem.carried += by;
                        letGoWait.duration = wait;
                        letGo.start();
                    }
                    SequentialAnimation {
                        id: letGo
                        PauseAnimation { id: letGoWait }
                        NumberAnimation {
                            target: lyricLineItem; property: "carried"; to: 0
                            duration: 560; easing.type: Easing.OutBack; easing.overshoot: 0.7
                        }
                    }

                    readonly property int distance: Math.abs(index - root.activeIndex)
                    readonly property bool isActive: index === root.activeIndex
                    readonly property bool isPast: index < root.activeIndex

                    readonly property string rawText: (modelData.text && modelData.text.length > 0) ? modelData.text : "♪"
                    readonly property real lineStart: modelData.time ?? 0
                    readonly property real lineEnd: {
                        if (index + 1 < LyricsService.lyricsLines.length) {
                            const nextTime = LyricsService.lyricsLines[index + 1].time;
                            if (typeof nextTime === "number" && nextTime > lineStart)
                                return nextTime;
                        }
                        return lineStart + Math.max(2.0, rawText.length * 0.075 + 0.6);
                    }
                    readonly property real rawGap: Math.max(0.3, lineEnd - lineStart)
                    readonly property real estimatedVocalTime: Math.max(1.1, rawText.length * 0.065 + 0.45)
                    readonly property real lineDuration: rawGap <= 3.5
                        ? Math.max(0.3, Math.min(rawGap, Math.max(rawGap * 0.88, estimatedVocalTime * 0.95)))
                        : Math.min(rawGap, Math.max(estimatedVocalTime, rawGap * 0.60))
                    // Word-level providers give each word its own start and
                    // duration. Convert the word being sung into the fraction of
                    // the line's characters already passed, which is the same
                    // 0..1 the gradient sweep below already consumes — so real
                    // karaoke timing needs no change to the rendering at all.
                    readonly property var words: modelData.words ?? null
                    function wordProgress(pos: real): real {
                        const list = lyricLineItem.words;
                        let total = 0;
                        for (let i = 0; i < list.length; i++)
                            total += Math.max(1, (list[i].text ?? "").length);
                        if (total <= 0)
                            return 0.0;

                        let passed = 0;
                        for (let i = 0; i < list.length; i++) {
                            const word = list[i];
                            const length = Math.max(1, (word.text ?? "").length);
                            const start = word.t;
                            const span = Math.max(0.001, word.d > 0 ? word.d
                                : ((i + 1 < list.length ? list[i + 1].t : start + 0.35) - start));
                            if (pos < start)
                                break;
                            if (pos >= start + span) {
                                passed += length;
                                continue;
                            }
                            passed += length * ((pos - start) / span);
                            break;
                        }
                        return Math.max(0.0, Math.min(1.0, passed / total));
                    }

                    readonly property real lineProgress: isActive
                        ? (lyricLineItem.words && lyricLineItem.words.length > 0
                            ? lyricLineItem.wordProgress(LyricsService.currentPosition)
                            : Math.max(0.0, Math.min(1.0, (LyricsService.currentPosition - lineStart) / Math.max(0.05, lineDuration))))
                        : (isPast ? 1.0 : 0.0)

                    readonly property bool wordMode: lyricLineItem.words && lyricLineItem.words.length > 0

                    // Syllables joined into words ("cup"+"boards"), so a row can
                    // only ever wrap where the singer actually leaves a gap.
                    readonly property var wordGroups: {
                        if (!lyricLineItem.wordMode)
                            return [];
                        const groups = [];
                        let current = [];
                        const list = lyricLineItem.words;
                        for (let i = 0; i < list.length; i++) {
                            current.push(list[i]);
                            if (list[i].sp || i === list.length - 1) {
                                groups.push(current);
                                current = [];
                            }
                        }
                        return groups;
                    }

                    // Rows filled by measured width, so every profile wraps where
                    // its own glyphs actually run out of room.
                    readonly property var wordRows: {
                        if (!lyricLineItem.wordMode)
                            return [];
                        // Re-wrap when the metrics change, same reason as subLines.
                        void (lineMetrics.averageCharacterWidth + lineMetrics.height);
                        const maxW = lyricColumn.width;
                        const gap = Math.round(lyricLineItem.autoFontSize * 0.3);
                        const rows = [];
                        let row = [];
                        let used = 0;
                        const groups = lyricLineItem.wordGroups;
                        for (let i = 0; i < groups.length; i++) {
                            let text = "";
                            for (let j = 0; j < groups[i].length; j++)
                                text += groups[i][j].text ?? "";
                            const width = lyricLineItem.measure(text);
                            if (row.length > 0 && used + gap + width > maxW) {
                                rows.push(row);
                                row = [];
                                used = 0;
                            }
                            used += (row.length > 0 ? gap : 0) + width;
                            row.push(groups[i]);
                        }
                        if (row.length > 0)
                            rows.push(row);
                        return rows;
                    }

                    readonly property real autoFontSize: {
                        const base = root.baseSize;
                        const len = rawText.length;
                        let size = base;
                        if (len > 50)
                            size = Math.max(12, base - 2);
                        else if (len > 34)
                            size = Math.max(13, base - 1);
                        return Math.round(size * root.styleSize);
                    }

                    // Real glyph widths for wrapping. A character-count estimate
                    // was fine for the UI font but overflows wide poster capitals
                    // and underfills narrow scripts.
                    FontMetrics {
                        id: lineMetrics
                        font.family: root.lineFont
                        font.pixelSize: lyricLineItem.autoFontSize
                        font.weight: root.lineWeightFor(true)
                        font.letterSpacing: root.lineLetterSpacing
                    }
                    function measure(text: string): real {
                        // Measure what is drawn: capitals when the profile shouts.
                        return lineMetrics.advanceWidth(root.lineUppercase ? text.toUpperCase() : text) * 1.04;
                    }

                    readonly property var subLines: {
                        // measure() is a function call, which QML does not track, so
                        // depend on the metrics directly — otherwise a profile switch
                        // (or a font finishing loading) keeps the old font's wrap.
                        void (lineMetrics.averageCharacterWidth + lineMetrics.height);
                        return root.splitIntoLines(rawText, lyricColumn.width, autoFontSize,
                            text => lyricLineItem.measure(text));
                    }
                    readonly property var subWeights: root.getSublineWeights(subLines)

                    width: lyricColumn.width
                    height: (lyricLineItem.wordMode ? karaokeLoader.implicitHeight : subLinesCol.implicitHeight) + 4

                    transformOrigin: root.textAlignment === Text.AlignHCenter ? Item.Center
                        : root.textAlignment === Text.AlignRight ? Item.Right : Item.Left
                    scale: lyricLineItem.isActive
                        ? (lineMouseArea.pressed ? root.activeScale * 0.96 : root.activeScale)
                        : (lineMouseArea.pressed ? 0.97 : (lineMouseArea.containsMouse ? 1.03 : 1.0))

                    Behavior on scale {
                        enabled: Appearance.animationsEnabled
                        NumberAnimation {
                            duration: 420
                            easing.type: Easing.OutCubic
                        }
                    }

                    Column {
                        id: subLinesCol
                        anchors.centerIn: parent
                        width: parent.width
                        spacing: 2
                        visible: !lyricLineItem.wordMode
                        opacity: lyricLineItem.silent ? 0 : 1
                        // Whole-line halo, drawn on the composed line so no inner clip
                        // can cut it into a box. Only the active line pays for it.
                        layer.enabled: lyricLineItem.isActive && !!root.lineGlowStyle && Appearance.effectsEnabled
                        layer.effect: GE.Glow {
                            radius: root.lineGlowStyle?.radius ?? 12
                            samples: 1 + 2 * Math.ceil(root.lineGlowStyle?.radius ?? 12)
                            spread: 0.0
                            color: root.lineGlowColor
                            transparentBorder: true
                        }

                        Repeater {
                            model: lyricLineItem.subLines

                            delegate: Item {
                                id: subLineItem
                                required property int index
                                required property string modelData

                                readonly property var weightRange: (lyricLineItem.subWeights && lyricLineItem.subWeights[index])
                                    ? lyricLineItem.subWeights[index]
                                    : ({ start: index / Math.max(1, lyricLineItem.subLines.length), end: (index + 1) / Math.max(1, lyricLineItem.subLines.length) })
                                readonly property real subStart: weightRange.start
                                readonly property real subEnd: weightRange.end
                                readonly property real subProgress: lyricLineItem.isActive
                                    ? Math.max(0.0, Math.min(1.0, (lyricLineItem.lineProgress - subStart) / Math.max(0.001, subEnd - subStart)))
                                    : (lyricLineItem.isPast ? 1.0 : 0.0)

                                // The sweep starts before the first letter and ends past the last.
                                readonly property real edge: subLineItem.subProgress * 1.12 - 0.05
                                // Stops that meet at the end would leave a finished line half lit.
                                readonly property color tail: ColorUtils.mix(root.sungColor, root.waitingColor,
                                    Math.max(0, Math.min(1, (subLineItem.subProgress - 0.88) / 0.1)))

                                // Everything in here is centred on the text, so a
                                // side alignment shrinks to it and moves over.
                                width: root.textAlignment === Text.AlignHCenter ? subLinesCol.width : subLineMask.implicitWidth
                                x: root.textAlignment === Text.AlignRight ? subLinesCol.width - width : 0
                                height: Math.ceil(Math.max(subLineInactive.implicitHeight, subLineMask.implicitHeight) + 2)

                                // Text mask for this specific subline (bounded to exact text width)
                                StyledText {
                                    id: subLineMask
                                    anchors.centerIn: parent
                                    text: modelData
                                    font.family: root.lineFont
                                    font.capitalization: root.lineUppercase ? Font.AllUppercase : Font.MixedCase
                                    font.letterSpacing: root.lineLetterSpacing
                                    font.pixelSize: lyricLineItem.autoFontSize
                                    font.weight: root.lineWeightFor(lyricLineItem.isActive)
                                    visible: false
                                }

                                // Neon-tube echo for line-timed lyrics, revealed with the sweep so it
                                // only trails what has already been sung.
                                Item {
                                    visible: root.outlineEcho && lyricLineItem.isActive && subLineItem.subProgress > 0.001
                                    x: Math.round((parent.width - subLineMask.implicitWidth) / 2)
                                    y: Math.round((parent.height - subLineMask.implicitHeight) / 2)
                                    width: Math.round(subLineMask.implicitWidth * subLineItem.subProgress) + (root.style.outline?.dx ?? 5) + 2
                                    height: subLineMask.implicitHeight + (root.style.outline?.dy ?? 4) + 2
                                    clip: true

                                StyledText {
                                    x: root.style.outline?.dx ?? 5
                                    y: root.style.outline?.dy ?? 4
                                    text: modelData
                                    font.family: root.lineFont
                                    font.capitalization: root.lineUppercase ? Font.AllUppercase : Font.MixedCase
                                    font.letterSpacing: root.lineLetterSpacing
                                    font.pixelSize: lyricLineItem.autoFontSize
                                    font.weight: root.lineWeightFor(true)
                                    color: "transparent"
                                    style: Text.Outline
                                    styleColor: root.styleColor(root.style.outline?.color ?? "theme")
                                    opacity: root.style.outline?.opacity ?? 0.5
                                }
                                }

                                // Inactive dimmed layer
                                StyledText {
                                    id: subLineInactive
                                    anchors.centerIn: parent
                                    text: modelData
                                    font.family: root.lineFont
                                    font.capitalization: root.lineUppercase ? Font.AllUppercase : Font.MixedCase
                                    font.letterSpacing: root.lineLetterSpacing
                                    font.pixelSize: lyricLineItem.autoFontSize
                                    font.weight: root.lineWeightFor(false)
                                    color: root.sungColor

                                    opacity: {
                                        if (lyricLineItem.isActive)
                                            return 0.0;
                                        return root.lineOpacity(lyricLineItem.distance, lyricLineItem.isPast);
                                    }

                                    Behavior on opacity {
                                        enabled: Appearance.animationsEnabled
                                        NumberAnimation {
                                            duration: Appearance.animation.elementMoveFast.duration
                                            easing.type: Appearance.animation.elementMoveFast.type
                                            easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
                                        }
                                    }
                                }

                                // Active line progressive gradient sweep matching exact text bounding box
                                Item {
                                    id: subLineActiveGradient
                                    anchors.centerIn: parent
                                    width: subLineMask.implicitWidth
                                    height: subLineMask.implicitHeight
                                    opacity: lyricLineItem.isActive ? 1.0 : 0.0
                                    visible: opacity > 0.01

                                    Behavior on opacity {
                                        enabled: Appearance.animationsEnabled
                                        NumberAnimation {
                                            duration: Appearance.animation.elementMoveFast.duration
                                            easing.type: Appearance.animation.elementMoveFast.type
                                            easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
                                        }
                                    }

                                    layer.enabled: opacity > 0.01
                                    layer.effect: GE.OpacityMask {
                                        maskSource: subLineMask
                                    }

                                    Rectangle {
                                        anchors.fill: parent

                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop {
                                                position: 0.0
                                                color: subLineItem.subProgress > 0.01 ? root.sungColor : root.waitingColor
                                            }
                                            GradientStop {
                                                position: Math.max(0.0, Math.min(1.0, subLineItem.edge - 0.06))
                                                color: root.sungColor
                                            }
                                            GradientStop {
                                                position: Math.max(0.0, Math.min(1.0, subLineItem.edge))
                                                color: subLineItem.subProgress > 0.001 ? root.singingColor : root.waitingColor
                                            }
                                            GradientStop {
                                                position: Math.max(0.0, Math.min(1.0, subLineItem.edge + 0.05))
                                                color: subLineItem.tail
                                            }
                                            GradientStop {
                                                position: 1.0
                                                color: subLineItem.tail
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // A break in the singing: three dots that fill up until it is over.
                    readonly property bool silent: (modelData.text ?? "").trim() === ""
                    Loader {
                        active: lyricLineItem.silent
                        anchors.verticalCenter: parent.verticalCenter
                        x: root.textAlignment === Text.AlignHCenter ? (parent.width - width) / 2
                            : root.textAlignment === Text.AlignRight ? parent.width - width : 0
                        opacity: lyricLineItem.isActive ? 1 : 0.16
                        Behavior on opacity {
                            enabled: Appearance.animationsEnabled
                            NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
                        }
                        sourceComponent: Row {
                            id: dots
                            readonly property real size: Math.round(lyricLineItem.autoFontSize * 0.34)
                            readonly property real through: !lyricLineItem.isActive ? 0
                                : Math.max(0, Math.min(1, (LyricsService.currentPosition - lyricLineItem.lineStart)
                                    / Math.max(0.5, lyricLineItem.rawGap - 0.4)))
                            spacing: dots.size * 0.8
                            Repeater {
                                model: 3
                                delegate: Rectangle {
                                    required property int index
                                    readonly property real full: Math.max(0, Math.min(1, dots.through * 3 - index))
                                    width: dots.size
                                    height: width
                                    radius: width / 2
                                    color: root.sungColor
                                    opacity: 0.35 + 0.65 * full
                                    scale: 0.8 + 0.2 * full
                                }
                            }
                        }
                    }

                    // Syllable path: each syllable fills as it is sung, lifts and
                    // swells on its onset, then settles — the per-word motion the
                    // plain gradient sweep cannot express.
                    Loader {
                        id: karaokeLoader
                        anchors.centerIn: parent
                        width: parent.width
                        active: lyricLineItem.wordMode
                        visible: active
                        // Whole-line halo, drawn on the composed line so no inner clip
                        // can cut it into a box. Only the active line pays for it.
                        layer.enabled: lyricLineItem.isActive && !!root.lineGlowStyle && Appearance.effectsEnabled
                        layer.effect: GE.Glow {
                            radius: root.lineGlowStyle?.radius ?? 12
                            samples: 1 + 2 * Math.ceil(root.lineGlowStyle?.radius ?? 12)
                            spread: 0.0
                            color: root.lineGlowColor
                            transparentBorder: true
                        }
                        sourceComponent: Column {
                            spacing: 2
                            width: karaokeLoader.width

                            Repeater {
                                model: lyricLineItem.wordRows

                                delegate: Row {
                                    id: karaokeRow
                                    required property var modelData
                                    spacing: Math.round(lyricLineItem.autoFontSize * 0.3)
                                    x: root.textAlignment === Text.AlignHCenter
                                        ? Math.round((karaokeLoader.width - width) / 2)
                                        : root.textAlignment === Text.AlignRight
                                            ? karaokeLoader.width - width
                                            : 0

                                    Repeater {
                                        model: karaokeRow.modelData

                                        delegate: Item {
                                            // One item per *word*, filled by its syllables' timings.
                                            // Drawing syllables separately broke connected scripts
                                            // ("A nother") and letter spacing across syllable joins.
                                            id: syllable
                                            required property var modelData
                                            readonly property string wordText: {
                                                let out = "";
                                                for (let i = 0; i < modelData.length; i++)
                                                    out += modelData[i].text ?? "";
                                                return out;
                                            }
                                            readonly property real progress: {
                                                if (lyricLineItem.isPast)
                                                    return 1.0;
                                                if (!lyricLineItem.isActive)
                                                    return 0.0;
                                                const pos = LyricsService.currentPosition;
                                                let total = 0;
                                                for (let i = 0; i < modelData.length; i++)
                                                    total += Math.max(1, (modelData[i].text ?? "").length);
                                                let passed = 0;
                                                for (let i = 0; i < modelData.length; i++) {
                                                    const part = modelData[i];
                                                    const length = Math.max(1, (part.text ?? "").length);
                                                    const span = Math.max(0.05, (part.d ?? 0) > 0 ? part.d : 0.3);
                                                    if (pos < part.t)
                                                        break;
                                                    if (pos >= part.t + span) {
                                                        passed += length;
                                                        continue;
                                                    }
                                                    passed += length * ((pos - part.t) / span);
                                                    break;
                                                }
                                                return Math.max(0.0, Math.min(1.0, passed / Math.max(1, total)));
                                            }
                                            // Only the word being sung right now gets the lift and the glow.
                                            readonly property bool singing: lyricLineItem.isActive
                                                && progress > 0.0 && progress < 1.0

                                            implicitWidth: syllableBase.implicitWidth
                                            implicitHeight: syllableBase.implicitHeight
                                            width: implicitWidth
                                            height: implicitHeight

                                            // Kept small: syllables sit inside words, and a bigger lift
                                            // reads as superscript ("ig" + raised "no" + "ring").
                                            // Words sit a hair low until they are sung and stay up after;
                                            // the ones the singer holds swell and glow as well.
                                            readonly property bool held: {
                                                const last = modelData[modelData.length - 1];
                                                return last.t + (last.d ?? 0) - modelData[0].t >= 0.7;
                                            }
                                            transformOrigin: Item.Bottom
                                            scale: singing && held ? 1.05 : 1.0
                                            transform: Translate {
                                                y: syllable.progress > 0 || !lyricLineItem.isActive ? 0 : lyricLineItem.autoFontSize * 0.07
                                                Behavior on y {
                                                    enabled: Appearance.animationsEnabled
                                                    NumberAnimation { duration: 380; easing.type: Easing.OutCubic }
                                                }
                                            }

                                            Behavior on scale {
                                                enabled: Appearance.animationsEnabled
                                                NumberAnimation {
                                                    duration: 420
                                                    easing.type: Easing.OutCubic
                                                }
                                            }
                                            StyledText {
                                                anchors.fill: syllableBase
                                                text: syllable.wordText
                                                font.family: root.lineFont
                                                font.capitalization: root.lineUppercase ? Font.AllUppercase : Font.MixedCase
                                                font.letterSpacing: root.lineLetterSpacing
                                                // The active line is scaled 1.18x; native glyphs are rasterized
                                                // at 1:1 and pixelate when stretched, distance-field ones do not.
                                                renderType: Text.QtRendering
                                                font.pixelSize: lyricLineItem.autoFontSize
                                                font.weight: root.lineWeightFor(true)
                                                color: root.glowColor
                                                opacity: (syllable.singing && syllable.held && root.glowStyle) ? (root.glowStyle.strength ?? 0.55) : 0.0
                                                visible: opacity > 0.01 && Appearance.effectsEnabled
                                                Behavior on opacity {
                                                    enabled: Appearance.animationsEnabled
                                                    NumberAnimation { duration: 360; easing.type: Easing.OutCubic }
                                                }
                                                layer.enabled: visible
                                                layer.effect: GE.Glow {
                                                    radius: root.glowStyle?.radius ?? 7
                                                    samples: 1 + 2 * Math.ceil(root.glowStyle?.radius ?? 7)
                                                    spread: 0.0
                                                    color: root.glowColor
                                                    transparentBorder: true
                                                }
                                            }

                                            // Neon-tube echo: an offset outline behind the word, revealed with the
                                            // fill so it never sits over words still to come — over those it
                                            // outshone the text and made it unreadable.
                                            Item {
                                                visible: root.outlineEcho && lyricLineItem.isActive && syllable.progress > 0.001
                                                width: Math.round(syllable.width * syllable.progress) + (root.style.outline?.dx ?? 5) + 2
                                                height: syllable.height + (root.style.outline?.dy ?? 4) + 2
                                                clip: true

                                            StyledText {
                                                x: root.style.outline?.dx ?? 5
                                                y: root.style.outline?.dy ?? 4
                                                text: syllable.wordText
                                                font.family: root.lineFont
                                                font.capitalization: root.lineUppercase ? Font.AllUppercase : Font.MixedCase
                                                font.letterSpacing: root.lineLetterSpacing
                                                renderType: Text.QtRendering
                                                font.pixelSize: lyricLineItem.autoFontSize
                                                font.weight: root.lineWeightFor(lyricLineItem.isActive)
                                                color: "transparent"
                                                style: Text.Outline
                                                styleColor: root.styleColor(root.style.outline?.color ?? "theme")
                                                opacity: root.style.outline?.opacity ?? 0.5
                                            }
                                            }

                                            StyledText {
                                                id: syllableBase
                                                text: syllable.wordText
                                                font.family: root.lineFont
                                                font.capitalization: root.lineUppercase ? Font.AllUppercase : Font.MixedCase
                                                font.letterSpacing: root.lineLetterSpacing
                                                // The active line is scaled 1.18x; native glyphs are rasterized
                                                // at 1:1 and pixelate when stretched, distance-field ones do not.
                                                renderType: Text.QtRendering
                                                font.pixelSize: lyricLineItem.autoFontSize
                                                font.weight: root.lineWeightFor(lyricLineItem.isActive)
                                                color: lyricLineItem.isActive ? root.waitingColor : root.sungColor
                                                opacity: root.lineOpacity(lyricLineItem.distance, lyricLineItem.isPast)
                                                Behavior on opacity {
                                                    enabled: Appearance.animationsEnabled
                                                    NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
                                                }
                                            }

                                            // The sung part, revealed left to right within the syllable itself.
                                            // While it is being sung its edge is soft; after, it is plain text.
                                            Item {
                                                width: syllable.width
                                                height: syllable.height
                                                visible: lyricLineItem.isActive && syllable.progress > 0.001
                                                layer.enabled: syllable.singing
                                                layer.effect: GE.OpacityMask {
                                                    maskSource: Rectangle {
                                                        id: sweep
                                                        width: syllable.width
                                                        height: syllable.height
                                                        // At least half an em soft, starting before the word and ending past it.
                                                        readonly property real soft: Math.min(1, lyricLineItem.autoFontSize * 0.7 / Math.max(1, width))
                                                        readonly property real edge: syllable.progress * (1 + soft)
                                                        gradient: Gradient {
                                                            orientation: Gradient.Horizontal
                                                            GradientStop { position: Math.max(0, Math.min(1, sweep.edge - sweep.soft)); color: Qt.rgba(1, 1, 1, Math.min(1, sweep.edge / sweep.soft)) }
                                                            GradientStop { position: Math.min(1, sweep.edge); color: Qt.rgba(1, 1, 1, Math.max(0, (sweep.edge - 1) / sweep.soft)) }
                                                        }
                                                    }
                                                }

                                                StyledText {
                                                    width: syllable.width
                                                    text: syllable.wordText
                                                    font.family: root.lineFont
                                                    font.capitalization: root.lineUppercase ? Font.AllUppercase : Font.MixedCase
                                                    font.letterSpacing: root.lineLetterSpacing
                                                    // The active line is scaled 1.18x; native glyphs are rasterized
                                                    // at 1:1 and pixelate when stretched, distance-field ones do not.
                                                    renderType: Text.QtRendering
                                                    font.pixelSize: lyricLineItem.autoFontSize
                                                    font.weight: root.lineWeightFor(lyricLineItem.isActive)
                                                    color: syllable.singing ? root.singingColor : root.sungColor
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: lineMouseArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            viewport.isUserScrolling = false;
                            resyncTimer.stop();
                            if (modelData.time !== undefined) {
                                LyricsService.seekToTime(modelData.time);
                            }
                        }
                        onWheel: wheel => {
                            viewport.handleUserScroll(wheel.angleDelta.y);
                            wheel.accepted = true;
                        }
                    }
                }
            }
        }
    }
}
