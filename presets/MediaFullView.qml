pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import "../common"
import "../services"
import "../components"
import "../components/lyricsProfiles.js" as LyricsProfiles

import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris

/**
 * MediaFullView - full-screen "now playing" view: large artwork and track info
 * with the synced lyric sheet beside it, or lyrics over the whole screen, and
 * one player bar along the bottom that leaves while nobody is using it.
 * Opened from the desktop media widget's full-view button.
 */
Scope {
    id: root

    readonly property MprisPlayer activePlayer: MprisController.activePlayer
    // The screen to open on; the one the player sits on, unless told otherwise.
    property var focusedScreen: Quickshell.screens[0] ?? null

    // Presentation lags the open state by a frame so the entrance animates from
    // its hidden values instead of snapping in with the window.
    property bool presented: false

    Component.onCompleted: {
        if (GlobalStates.mediaFullViewOpen)
            Qt.callLater(() => { root.presented = GlobalStates.mediaFullViewOpen; });
    }

    Connections {
        target: GlobalStates
        function onMediaFullViewOpenChanged(): void {
            if (GlobalStates.mediaFullViewOpen) {
                closingTimer.stop();
                Qt.callLater(() => { root.presented = GlobalStates.mediaFullViewOpen; });
            } else {
                root.presented = false;
                closingTimer.restart();
            }
        }
    }

    // Keeps the window alive while the exit animation plays.
    Timer {
        id: closingTimer
        interval: 320
    }

    Loader {
        id: fullViewLoader
        active: GlobalStates.mediaFullViewOpen || closingTimer.running

        sourceComponent: PanelWindow {
            id: fullViewRoot
            visible: true
            screen: root.focusedScreen

            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0
            color: "transparent"
            // Nothing shows through once it is up. Told so from the start, the compositor
            // needn't draw the desktop under it, at the price of opening from black.
            surfaceFormat.opaque: LyricsService.weak
            WlrLayershell.namespace: "quickshell:mediaFullView"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: GlobalStates.mediaFullViewOpen
                ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            PlayerBase {
                id: playerBase
                player: root.activePlayer
            }

            // White over the blurred art; over Folio's page, the page's own ink.
            property color ink: fullViewRoot.pageFull ? (fullStage.item?.pageInk ?? "#ffffff") : "#ffffff"
            Behavior on ink { enabled: Appearance.animationsEnabled; ColorAnimation { duration: 820; easing.type: Easing.InOutSine } }
            readonly property color inkMuted: ColorUtils.applyAlpha(fullViewRoot.ink, 0.62)
            readonly property color inkFaint: ColorUtils.applyAlpha(fullViewRoot.ink, 0.38)
            property QtObject blendedColors: AdaptedMaterialScheme {
                color: playerBase.artDominantColor
            }
            // Always over the dark scrim, so lightened until it carries.
            readonly property color accent: ColorUtils.ensureReadable(
                fullViewRoot.blendedColors?.colPrimary ?? Appearance.colors.colPrimary, "#1a1a1a", 8)

            // The bar's highlight: the art's accent, or ink on Folio's page.
            readonly property color barAccent: fullViewRoot.pageFull ? fullViewRoot.ink : fullViewRoot.accent
            readonly property color barAccentInk: fullViewRoot.pageFull ? fullViewRoot.pagePaper
                : ColorUtils.ensureReadable(fullViewRoot.blendedColors?.colOnPrimary ?? Appearance.colors.colOnPrimary,
                    fullViewRoot.accent, 6)

            readonly property bool lyricsAvailable: LyricsService.status === "ok"
                && LyricsService.lyricsLines.length > 0
            // The sheet must be mounted for LyricsService to fetch anything — it
            // only runs while a visible lyric view is subscribed — so this follows
            // the toggle, never the availability it would otherwise gate itself on.
            readonly property bool lyricsShown: GlobalStates.mediaFullViewLyrics

            readonly property string lyricsStyleName: curtain.name || curtain.wanted
            StyleCurtain { id: curtain }
            // About to change to a style that takes the whole screen.
            readonly property bool fillingUp: lyricsShown && lyricsAvailable && curtain.wanted !== lyricsStyleName
                && ["kinetic", "page"].includes(LyricsProfiles.profiles[curtain.wanted]?.mode ?? "")
            readonly property var lyricsProfile: LyricsProfiles.profiles[lyricsStyleName]
                ?? LyricsProfiles.profiles["default"]
            // Reel and the other lyric-edit looks set lines wider than their frame
            // and pan a camera across them, so a column would cut them off. They
            // take the whole screen instead, with the player bar over the bottom.
            readonly property bool kineticStyle: ["kinetic", "page"].includes(lyricsProfile?.mode ?? "")
            // A page has something to show for a song without lyrics as well.
            readonly property bool pageUp: lyricsProfile?.mode === "page" && playerBase.effectiveTitle !== ""
                && LyricsService.status !== "no_info"
            readonly property bool kineticFull: lyricsShown && kineticStyle && (lyricsAvailable || pageUp)
            // Folio covers the whole screen with its page, player bar included.
            readonly property bool pageFull: kineticFull && lyricsProfile?.mode === "page"
            property color pagePaper: fullStage.item?.pagePaper ?? "transparent"
            Behavior on pagePaper { enabled: Appearance.animationsEnabled; ColorAnimation { duration: 820; easing.type: Easing.InOutSine } }
            // The page hides whatever is under it.
            readonly property bool underPage: pageFull && fullStage.opacity === 1 && curtain.shown === 1
            // Side-by-side needs the room; narrow outputs keep the art alone.
            readonly property bool wide: width >= 1100
            readonly property bool sheetShown: wide && lyricsShown && !kineticStyle && lyricsAvailable

            // Over full-screen lyrics the player bar goes away, pointer and all,
            // a moment after the last sign of the reader.
            property bool idle: false
            readonly property bool barShown: root.presented && !(idle && kineticFull && playerBase.effectiveIsPlaying)
            function wake(): void {
                fullViewRoot.idle = false;
                idleTimer.restart();
            }
            Timer {
                id: idleTimer
                interval: 3200
                running: true
                onTriggered: {
                    if (barHover.hovered || timeline.dragging)
                        idleTimer.restart();
                    else
                        fullViewRoot.idle = true;
                }
            }
            // A new song shows its name.
            readonly property string songKey: playerBase.songKey
            onSongKeyChanged: fullViewRoot.wake()

            // The lyric line being sung at a time, for the timeline.
            function lineAt(seconds: real): string {
                const lines = LyricsService.lyricsLines;
                let text = "";
                for (let i = 0; i < lines.length && lines[i].time <= seconds - LyricsService.shift; i++)
                    text = lines[i].text ?? "";
                return text;
            }

            readonly property string lyricsStatusText: LyricsService.status === "loading"
                ? Translation.tr("Looking for lyrics…")
                : Translation.tr("No synced lyrics for this track")

            // The sheet normally drives the fetch by being visible, but the
            // no-lyrics layout mounts no sheet at all, so the view subscribes on
            // its own behalf — otherwise lyrics could never arrive to switch to.
            property bool _lyricsSubscribed: false
            function syncLyricsSubscription(): void {
                const want = fullViewRoot.lyricsShown;
                if (want === fullViewRoot._lyricsSubscribed)
                    return;
                fullViewRoot._lyricsSubscribed = want;
                if (want)
                    LyricsService.subscribe();
                else
                    LyricsService.unsubscribe();
            }
            onLyricsShownChanged: fullViewRoot.syncLyricsSubscription()
            Component.onCompleted: fullViewRoot.syncLyricsSubscription()
            Component.onDestruction: {
                if (fullViewRoot._lyricsSubscribed) {
                    fullViewRoot._lyricsSubscribed = false;
                    LyricsService.unsubscribe();
                }
            }
            readonly property real seekStep: 5
            // Kept in the settings, so it is as it was left the next time.
            readonly property real textScale: Math.max(fullViewRoot.textScaleMin,
                Math.min(fullViewRoot.textScaleMax, Config.options?.media?.fullViewTextScale ?? 1.0))

            readonly property real textScaleMin: 0.4
            readonly property real textScaleMax: 2.0
            readonly property real textScaleStep: 0.15

            function nudgeTextScale(delta: real): void {
                Config.setNestedValue("media.fullViewTextScale", Math.round(Math.max(fullViewRoot.textScaleMin,
                    Math.min(fullViewRoot.textScaleMax, fullViewRoot.textScale + delta)) * 100) / 100);
            }

            function cycleLyricsStyle(): void {
                const order = LyricsProfiles.order;
                const current = order.indexOf(curtain.wanted);
                Config.setNestedValue("media.lyricsStyle", order[(current + 1) % order.length]);
            }

            function seekBy(delta: real): void {
                if (!playerBase.effectiveCanSeek)
                    return;
                const target = Math.max(0, Math.min(
                    playerBase.effectiveLength > 0 ? playerBase.effectiveLength : Number.MAX_VALUE,
                    playerBase.effectivePosition + delta));
                playerBase.seek(target);
            }

            FocusScope {
                id: inputScope
                anchors.fill: parent
                focus: true
                Component.onCompleted: inputScope.forceActiveFocus()

                Keys.onEscapePressed: GlobalStates.mediaFullViewOpen = false
                Keys.onPressed: event => {
                    fullViewRoot.wake();
                    if (event.key === Qt.Key_Plus || event.key === Qt.Key_Equal) {
                        fullViewRoot.nudgeTextScale(fullViewRoot.textScaleStep);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Minus) {
                        fullViewRoot.nudgeTextScale(-fullViewRoot.textScaleStep);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_0) {
                        Config.setNestedValue("media.fullViewTextScale", 1.0);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_M && volume.visible) {
                        volume.toggleMute();
                        event.accepted = true;
                    } else if ((event.key === Qt.Key_BracketLeft || event.key === Qt.Key_BracketRight) && timing.visible) {
                        timing.nudge(event.key === Qt.Key_BracketLeft ? -0.1 : 0.1);
                        event.accepted = true;
                    }
                }
                Keys.onUpPressed: { fullViewRoot.wake(); volume.nudge(0.05); }
                Keys.onDownPressed: { fullViewRoot.wake(); volume.nudge(-0.05); }
                Keys.onSpacePressed: {
                    fullViewRoot.wake();
                    playerBase.togglePlaying();
                }
                // Arrows scrub; with Shift they move between tracks.
                Keys.onLeftPressed: event => {
                    fullViewRoot.wake();
                    if (event.modifiers & Qt.ShiftModifier)
                        playerBase.previous();
                    else
                        fullViewRoot.seekBy(-fullViewRoot.seekStep);
                }
                Keys.onRightPressed: event => {
                    fullViewRoot.wake();
                    if (event.modifiers & Qt.ShiftModifier)
                        playerBase.next();
                    else
                        fullViewRoot.seekBy(fullViewRoot.seekStep);
                }

                HoverHandler {
                    property point last
                    // Resting on the view is not using it; only movement counts.
                    onPointChanged: {
                        const at = point.position;
                        if (Math.abs(at.x - last.x) + Math.abs(at.y - last.y) > 2) {
                            last = at;
                            fullViewRoot.wake();
                        }
                    }
                }

                // Blurred artwork, and a scrim over it, darkest at the edges so the centre
                // reads as a stage. They hardly ever change, so they are kept as one
                // picture, small since nothing in it is sharp: worked out anew for every
                // frame over the whole screen they cost more than the lyrics.
                Item {
                    anchors.fill: parent
                    visible: !fullViewRoot.underPage
                    opacity: root.presented ? 1 : 0
                    layer.enabled: true
                    layer.smooth: true
                    layer.textureSize: Qt.size(Math.ceil(width / 4), Math.ceil(height / 4))

                    Behavior on opacity {
                        enabled: Appearance.animationsEnabled
                        NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
                    }

                    PlayerBackdrop {
                        id: backdrop
                        anchors.fill: parent
                        source: playerBase.displayedArtFilePath
                        pixels: 480
                        // A touch of drift keeps the still frame from feeling frozen.
                        scale: root.presented ? 1.08 : 1.14

                        Behavior on scale {
                            enabled: Appearance.animationsEnabled
                            NumberAnimation { duration: 1200; easing.type: Easing.OutCubic }
                        }

                        layer.enabled: Appearance.effectsEnabled
                        layer.effect: MultiEffect {
                            source: backdrop
                            anchors.fill: source
                            saturation: 0.35
                            blurEnabled: true
                            blurMax: 64
                            blur: 1
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: Qt.rgba(0, 0, 0, playerBase.displayedArtFilePath !== "" ? 0.62 : 0.88)
                    }
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            orientation: Gradient.Vertical
                            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.45) }
                            GradientStop { position: 0.45; color: "transparent" }
                            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.55) }
                        }
                    }
                }

                // Swallows clicks that miss the controls. A single click used to
                // close the view, which fired constantly while clicking lyrics or
                // just tapping the screen; closing is Escape, the button, or a
                // deliberate double click out here.
                MouseArea {
                    anchors.fill: parent
                    cursorShape: fullViewRoot.barShown ? Qt.ArrowCursor : Qt.BlankCursor
                    onDoubleClicked: GlobalStates.mediaFullViewOpen = false
                }

                // Lyric-edit looks own the whole surface; nothing clips them.
                Loader {
                    id: fullStage
                    anchors.fill: parent
                    // Stop short of the bar so a panning line never runs under it.
                    anchors.bottomMargin: fullViewRoot.kineticFull && !fullViewRoot.pageFull ? fullViewRoot.height - bar.y : 0
                    active: fullViewRoot.kineticFull
                    visible: active
                    opacity: root.presented && curtain.shown > 0.3 ? 1 : 0

                    Behavior on opacity {
                        enabled: Appearance.animationsEnabled
                        NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
                    }

                    sourceComponent: PlayerLyrics {
                        showPlaceholder: true
                        textAlignment: Text.AlignHCenter
                        baseSize: Math.round(Appearance.font.pixelSize.huge * fullViewRoot.textScale)
                        sizeScale: fullViewRoot.textScale
                        // Keeps huge-stage type inside the glyph cache's clean range.
                        kineticMaxSize: Math.round(
                            Math.max(120, Math.min(260, fullViewRoot.height * 0.14))
                            * fullViewRoot.textScale)
                        activeColor: "#ffffff"
                        textColor: ColorUtils.applyAlpha("#ffffff", 0.45)
                        indicatorColor: fullViewRoot.accent
                        // A page keeps its type clear of the bar.
                        pageTopInset: 40
                        songTitle: StringUtils.cleanMusicTitle(playerBase.effectiveTitle)
                        songArtist: playerBase.effectiveArtist
                        songArt: playerBase.displayedArtFilePath
                        songWay: playerBase.slideDirection
                        pageBottomInset: fullViewRoot.height - bar.y + 20
                    }
                }

                // ── Cover, name and lyric sheet ──────────────────────────────
                // Whenever the lyrics are not filling the screen themselves. With
                // a sheet the name goes under the cover and the lyrics beside it;
                // without one the name takes their place, set large.
                Item {
                    id: stage
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        bottom: bar.top
                        topMargin: 56
                        bottomMargin: 32
                    }
                    visible: opacity > 0
                    opacity: root.presented && !fullViewRoot.kineticFull && !fullViewRoot.fillingUp ? 1 : 0
                    scale: root.presented ? 1 : 0.97
                    Behavior on opacity {
                        enabled: Appearance.animationsEnabled
                        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                    }
                    Behavior on scale {
                        enabled: Appearance.animationsEnabled
                        NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
                    }

                    readonly property bool sheet: fullViewRoot.sheetShown
                    readonly property bool hero: fullViewRoot.wide && !sheet
                    readonly property real gap: Math.round(Math.max(48, width * 0.05))
                    readonly property real artSize: Math.round(sheet
                        ? Math.min(height * 0.76, width * 0.3)
                        : hero ? Math.min(height * 0.84, width * 0.36)
                        : Math.min(height * 0.68, width * 0.72))
                    readonly property real sideWidth: Math.round(Math.min(width * 0.44, 1100))
                    readonly property real rowX: Math.round((width - artSize - gap - sideWidth) / 2)

                    Item {
                        id: cover
                        width: stage.artSize
                        height: stage.artSize
                        x: fullViewRoot.wide ? stage.rowX : (stage.width - width) / 2
                        y: Math.round((stage.height - height - (stage.hero ? 0 : names.height + 24)) / 2)
                        Behavior on x { enabled: Appearance.animationsEnabled && root.presented; NumberAnimation { duration: 420; easing.type: Easing.InOutCubic } }
                        Behavior on y { enabled: Appearance.animationsEnabled && root.presented; NumberAnimation { duration: 420; easing.type: Easing.InOutCubic } }

                        // Paused art sits back a little; playing art steps forward.
                        scale: playerBase.effectiveIsPlaying ? 1.0 : 0.96
                        Behavior on scale {
                            enabled: Appearance.animationsEnabled
                            NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
                        }

                        StyledRectangularShadow {
                            target: artwork
                            radius: artwork.artRadius
                        }

                        PlayerArtwork {
                            id: artwork
                            anchors.fill: parent
                            artSource: playerBase.displayedArtFilePath
                            transitionKey: playerBase.mediaTransitionKey
                            downloaded: playerBase.downloaded
                            slideDirection: playerBase.slideDirection
                            artRadius: Appearance.rounding.small
                            placeholderColor: ColorUtils.applyAlpha(fullViewRoot.ink, 0.08)
                            iconColor: fullViewRoot.inkMuted
                            iconSize: 64
                        }
                    }

                    Column {
                        id: names
                        readonly property int align: fullViewRoot.wide ? Text.AlignLeft : Text.AlignHCenter
                        readonly property real titleSize: Math.round(stage.hero
                            ? Math.max(36, Math.min(112, stage.width * 0.044))
                            : Math.max(22, Math.min(44, stage.artSize * 0.07)))
                        width: stage.hero ? stage.sideWidth : stage.artSize
                        x: stage.hero ? cover.x + stage.artSize + stage.gap : cover.x
                        y: stage.hero ? Math.round((stage.height - height) / 2) : cover.y + stage.artSize + 24
                        spacing: Math.round(titleSize * 0.16)

                        PlayerSongText {
                            width: parent.width
                            horizontalAlignment: names.align
                            text: StringUtils.cleanMusicTitle(playerBase.effectiveTitle)
                                || Translation.tr("Nothing playing")
                            song: fullViewRoot.songKey
                            way: playerBase.slideDirection
                            pixelSize: names.titleSize
                            weight: Font.Bold
                            letterSpacing: -names.titleSize * 0.015
                            lineHeight: 1.05
                            color: fullViewRoot.ink
                            wrapMode: Text.Wrap
                            maximumLineCount: stage.hero ? 3 : 1
                        }
                        PlayerSongText {
                            width: parent.width
                            horizontalAlignment: names.align
                            text: playerBase.effectiveArtist
                            visible: text !== ""
                            pixelSize: Math.round(names.titleSize * (stage.hero ? 0.42 : 0.58))
                            color: fullViewRoot.inkMuted
                            song: fullViewRoot.songKey
                            way: playerBase.slideDirection
                        }
                        StyledText {
                            width: parent.width
                            horizontalAlignment: names.align
                            visible: fullViewRoot.lyricsShown && !fullViewRoot.lyricsAvailable
                            text: fullViewRoot.lyricsStatusText
                            font.pixelSize: Appearance.font.pixelSize.normal
                            color: fullViewRoot.inkFaint
                            elide: Text.ElideRight
                        }
                    }

                    PlayerLyrics {
                        visible: stage.sheet && stage.visible
                        x: cover.x + stage.artSize + stage.gap
                        width: stage.sideWidth
                        height: stage.height
                        showPlaceholder: true
                        textAlignment: Text.AlignLeft
                        baseSize: Math.round(Math.max(24, Math.min(46, stage.artSize * 0.075)) * fullViewRoot.textScale)
                        sizeScale: fullViewRoot.textScale
                        activeScale: 1.12
                        lineSpacing: 18
                        activeColor: fullViewRoot.ink
                        textColor: ColorUtils.applyAlpha(fullViewRoot.ink, 0.45)
                        indicatorColor: fullViewRoot.accent
                    }
                }

                // ── Player bar ───────────────────────────────────────────────
                // Paper, or shade, coming up behind it from the screen's edge.
                Rectangle {
                    id: barShade
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: parent.height - bar.y + 56
                    visible: opacity > 0
                    opacity: fullViewRoot.kineticFull ? bar.opacity : 0
                    readonly property color tone: fullViewRoot.pageFull ? fullViewRoot.pagePaper : "#000000"
                    readonly property real strength: fullViewRoot.pageFull ? 0.94 : 0.6
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: ColorUtils.applyAlpha(barShade.tone, 0) }
                        GradientStop { position: 0.36; color: ColorUtils.applyAlpha(barShade.tone, barShade.strength) }
                        GradientStop { position: 1.0; color: ColorUtils.applyAlpha(barShade.tone, barShade.strength) }
                    }
                }

                // Swallows clicks, so a double click on the player does not close.
                MouseArea {
                    id: bar
                    readonly property real side: Math.round(Math.max(28, Math.min(72, parent.width * 0.03)))
                    x: side
                    width: parent.width - 2 * side
                    height: 104
                    y: parent.height - height - 44
                    visible: opacity > 0
                    opacity: fullViewRoot.barShown ? 1 : 0
                    transform: Translate {
                        y: fullViewRoot.barShown ? 0 : 16
                        Behavior on y {
                            enabled: Appearance.animationsEnabled
                            NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
                        }
                    }
                    Behavior on opacity {
                        enabled: Appearance.animationsEnabled
                        NumberAnimation { duration: fullViewRoot.barShown ? 180 : 600; easing.type: Easing.OutCubic }
                    }

                    HoverHandler { id: barHover }

                    StyledText {
                        id: elapsed
                        anchors.verticalCenter: timeline.verticalCenter
                        width: Math.max(implicitWidth, total.implicitWidth)
                        text: StringUtils.friendlyTimeForSeconds(timeline.previewPosition)
                        font.pixelSize: Appearance.font.pixelSize.small
                        font.family: Appearance.font.family.numbers
                        color: fullViewRoot.inkMuted
                    }
                    StyledText {
                        id: total
                        anchors { right: parent.right; verticalCenter: timeline.verticalCenter }
                        text: StringUtils.friendlyTimeForSeconds(playerBase.effectiveLength)
                        font.pixelSize: Appearance.font.pixelSize.small
                        font.family: Appearance.font.family.numbers
                        color: fullViewRoot.inkMuted
                    }

                    // A tick for every lyric line; pointing at one reads it out.
                    PlayerTimeline {
                        id: timeline
                        anchors {
                            left: elapsed.right
                            right: total.left
                            leftMargin: 14
                            rightMargin: 14
                        }
                        height: 24
                        position: playerBase.effectivePosition
                        length: playerBase.effectiveLength
                        canSeek: playerBase.effectiveCanSeek
                        isPlaying: playerBase.effectiveIsPlaying
                        thickness: 3
                        activeThickness: 6
                        ink: fullViewRoot.ink
                        fill: fullViewRoot.barAccent
                        marks: fullViewRoot.lyricsShown && fullViewRoot.lyricsAvailable
                            ? LyricsService.lyricsLines.filter(line => (line.text ?? "").trim() !== "").map(line => line.time) : []
                        describe: seconds => {
                            const line = fullViewRoot.lyricsShown && fullViewRoot.lyricsAvailable ? fullViewRoot.lineAt(seconds) : "";
                            const time = StringUtils.friendlyTimeForSeconds(seconds);
                            return line !== "" ? `${time}   ${line}` : time;
                        }
                        onSeekRequested: seconds => playerBase.seek(seconds)
                    }

                    Item {
                        id: barRow
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        height: 64
                        readonly property real wing: (width - transport.width) / 2 - 24

                        // What is playing, or where from when the stage says what.
                        Row {
                            id: barNames
                            height: parent.height
                            spacing: 14
                            width: barRow.wing

                            Item {
                                id: thumb
                                width: visible ? 64 : 0
                                height: 64
                                visible: fullViewRoot.kineticFull && playerBase.displayedArtFilePath !== ""
                                PlayerArtwork {
                                    anchors.fill: parent
                                    artSource: playerBase.displayedArtFilePath
                                    transitionKey: playerBase.mediaTransitionKey
                                    downloaded: playerBase.downloaded
                                    slideDirection: playerBase.slideDirection
                                    artRadius: Appearance.rounding.verysmall
                                    placeholderColor: "transparent"
                                    iconColor: fullViewRoot.inkMuted
                                }
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - (thumb.visible ? thumb.width + parent.spacing : 0)
                                spacing: 2
                                PlayerSongText {
                                    width: parent.width
                                    song: fullViewRoot.songKey
                                    way: playerBase.slideDirection
                                    text: fullViewRoot.kineticFull
                                        ? (StringUtils.cleanMusicTitle(playerBase.effectiveTitle) || Translation.tr("Nothing playing"))
                                        : (root.activePlayer?.trackAlbum ?? "")
                                    visible: text !== ""
                                    pixelSize: Appearance.font.pixelSize.larger
                                    weight: Font.DemiBold
                                    color: fullViewRoot.ink
                                }
                                PlayerSongText {
                                    width: parent.width
                                    song: fullViewRoot.songKey
                                    way: playerBase.slideDirection
                                    text: fullViewRoot.kineticFull ? playerBase.effectiveArtist
                                        : (root.activePlayer?.identity ?? "")
                                    visible: text !== ""
                                    pixelSize: Appearance.font.pixelSize.normal
                                    color: fullViewRoot.inkMuted
                                }
                            }
                        }

                        Row {
                            id: transport
                            anchors.centerIn: parent
                            spacing: 14

                            PlayerIconButton {
                                anchors.verticalCenter: parent.verticalCenter
                                size: 48
                                iconSize: 30
                                glyph: "skip_previous"
                                tip: Translation.tr("Previous")
                                ink: fullViewRoot.ink
                                enabled: playerBase.effectiveCanGoPrevious
                                onClicked: playerBase.previous()
                            }
                            PlayerIconButton {
                                size: 64
                                iconSize: 34
                                solid: true
                                glyph: playerBase.effectiveIsPlaying ? "pause" : "play_arrow"
                                tip: playerBase.effectiveIsPlaying ? Translation.tr("Pause") : Translation.tr("Play")
                                ink: fullViewRoot.barAccent
                                paper: fullViewRoot.barAccentInk
                                onClicked: playerBase.togglePlaying()
                            }
                            PlayerIconButton {
                                anchors.verticalCenter: parent.verticalCenter
                                size: 48
                                iconSize: 30
                                glyph: "skip_next"
                                tip: Translation.tr("Next")
                                ink: fullViewRoot.ink
                                enabled: playerBase.effectiveCanGoNext
                                onClicked: playerBase.next()
                            }
                        }

                        Row {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 4

                            PlayerVolume {
                                id: volume
                                size: 44
                                iconSize: 23
                                reach: 120
                                ink: fullViewRoot.ink
                                fill: fullViewRoot.barAccent
                            }
                            PlayerTiming {
                                id: timing
                                size: 44
                                iconSize: 22
                                visible: fullViewRoot.lyricsShown && fullViewRoot.lyricsAvailable
                                ink: fullViewRoot.ink
                            }
                            PlayerIconButton {
                                size: 44
                                visible: fullViewRoot.lyricsShown && fullViewRoot.wide
                                enabled: fullViewRoot.textScale > fullViewRoot.textScaleMin
                                glyph: "text_decrease"
                                tip: Translation.tr("Smaller lyrics (%1%)").arg(Math.round(fullViewRoot.textScale * 100))
                                ink: fullViewRoot.ink
                                onClicked: fullViewRoot.nudgeTextScale(-fullViewRoot.textScaleStep)
                            }
                            PlayerIconButton {
                                size: 44
                                visible: fullViewRoot.lyricsShown && fullViewRoot.wide
                                enabled: fullViewRoot.textScale < fullViewRoot.textScaleMax
                                glyph: "text_increase"
                                tip: Translation.tr("Bigger lyrics (%1%)").arg(Math.round(fullViewRoot.textScale * 100))
                                ink: fullViewRoot.ink
                                onClicked: fullViewRoot.nudgeTextScale(fullViewRoot.textScaleStep)
                            }
                            PlayerIconButton {
                                size: 44
                                visible: fullViewRoot.lyricsShown
                                glyph: fullViewRoot.lyricsProfile?.icon ?? "palette"
                                tip: Translation.tr("Lyric style: %1").arg(Translation.tr(fullViewRoot.lyricsProfile?.label ?? ""))
                                ink: fullViewRoot.ink
                                onClicked: fullViewRoot.cycleLyricsStyle()
                            }
                            PlayerIconButton {
                                size: 44
                                lit: fullViewRoot.lyricsShown
                                glyph: "lyrics"
                                tip: !fullViewRoot.lyricsShown ? Translation.tr("Show lyrics")
                                    : fullViewRoot.lyricsAvailable ? Translation.tr("Hide lyrics")
                                    : Translation.tr("Hide lyrics (none found for this track)")
                                ink: fullViewRoot.ink
                                onClicked: GlobalStates.mediaFullViewLyrics = !GlobalStates.mediaFullViewLyrics
                            }
                            PlayerIconButton {
                                size: 44
                                glyph: "close_fullscreen"
                                tip: Translation.tr("Close")
                                ink: fullViewRoot.ink
                                onClicked: GlobalStates.mediaFullViewOpen = false
                            }
                        }
                    }
                }

                // Key hints: there on opening, then out of the way.
                StyledText {
                    id: hints
                    anchors {
                        bottom: parent.bottom
                        horizontalCenter: parent.horizontalCenter
                        bottomMargin: 14
                    }
                    property bool fresh: true
                    Timer { running: true; interval: 7000; onTriggered: hints.fresh = false }
                    text: Translation.tr("Space play · ← → seek · Shift + ← → track · ↑ ↓ volume · + − text · [ ] lyric timing · Esc close")
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: fullViewRoot.inkMuted
                    visible: opacity > 0
                    opacity: fresh && fullViewRoot.barShown ? 1 : 0
                    Behavior on opacity {
                        enabled: Appearance.animationsEnabled
                        NumberAnimation { duration: 500; easing.type: Easing.OutCubic }
                    }
                }
            }
        }
    }
}
