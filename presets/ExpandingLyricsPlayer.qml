pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Qt5Compat.GraphicalEffects as GE
import Quickshell.Services.Mpris
import "../common"
import "../services"
import "../components"
import "../components/lyricsProfiles.js" as LyricsProfiles

Item {
    id: root
    property MprisPlayer player: null
    property list<real> visualizerPoints: []
    property real radius: Appearance.zzzEverywhere ? Appearance.zzz.panelRadius : Appearance.angelEverywhere ? Appearance.angel.roundingNormal : Appearance.rounding.verylarge
    property real screenX: 0
    property real screenY: 0

    readonly property bool isBrowserOrVideo: MprisController._isBrowserPlayer(root.player) || MprisController._isBrowserYoutubePlayer(root.player)
    readonly property bool canHaveLyrics: !root.isBrowserOrVideo
    readonly property bool lyricsExpanded: root.canHaveLyrics && Config.getNestedValue("background.widgets.mediaControls.lyricsExpanded", false)
    // The player strip: the whole card without lyrics, a band above them with.
    readonly property real stripHeight: root.lyricsExpanded ? 92 : card.height

    readonly property string vizType: Config.getNestedValue("background.widgets.mediaControls.visualizerType", "wave")
    readonly property string vizPosition: Config.getNestedValue("background.widgets.mediaControls.visualizerPosition", "bottom")

    PlayerBase {
        id: playerBase
        positionUpdatesActive: root.visible && !GlobalStates.mediaFullViewOpen
        player: root.player
    }

    property color themeSourceColor: playerBase.artDominantColor
    property QtObject blendedColors: AdaptedMaterialScheme {
        color: root.themeSourceColor
    }

    readonly property color surfaceColor: Appearance.zzzEverywhere ? Appearance.zzz.paper
        : Appearance.inirEverywhere ? playerBase.inirLayer1
        : Appearance.auroraEverywhere ? "transparent"
        : (root.blendedColors?.colLayer0 ?? Appearance.colors.colLayer0)
    readonly property color themeInk: Appearance.zzzEverywhere ? Appearance.zzz.ink
        : Appearance.inirEverywhere ? playerBase.inirText
        : (root.blendedColors?.colOnLayer0 ?? Appearance.colors.colOnLayer0)
    readonly property color themeAccent: Appearance.zzzEverywhere ? Appearance.zzz.accent
        : Appearance.inirEverywhere ? playerBase.inirPrimary
        : (root.blendedColors?.colPrimary ?? Appearance.colors.colPrimary)
    readonly property color themeAccentInk: Appearance.zzzEverywhere ? Appearance.zzz.onSticker
        : Appearance.inirEverywhere ? Appearance.inir.colOnPrimary
        : (root.blendedColors?.colOnPrimary ?? Appearance.colors.colOnPrimary)

    // What the text really sits on: the surface with the blurred cover over it.
    readonly property color ground: !root.washed ? Appearance.colors.colLayer0
        : ColorUtils.mix(root.surfaceColor.a > 0 ? root.surfaceColor : Appearance.colors.colLayer0,
            playerBase.colorQuantizer?.colors[0] ?? root.surfaceColor, 1 - root.washStrength)
    readonly property bool washed: playerBase.displayedArtFilePath !== "" && !Appearance.zzzEverywhere
    readonly property real washStrength: 0.3
    readonly property color clearInk: root.washed ? ColorUtils.ensureReadable(root.themeInk, root.ground, 9) : root.themeInk
    readonly property color clearAccent: root.washed ? ColorUtils.ensureReadable(root.themeAccent, root.ground, 5.5) : root.themeAccent
    readonly property color clearAccentInk: root.washed ? ColorUtils.ensureReadable(root.themeAccentInk, root.clearAccent, 6) : root.themeAccentInk

    // On a Folio page the strip is cut from the same sheet: its paper, its ink,
    // and no colour of its own.
    readonly property bool paged: root.lyricsExpanded && lyricSheet.pageUp
    property color ink: root.paged ? lyricSheet.pageInk : root.clearInk
    property color paper: root.paged ? lyricSheet.pagePaper : root.surfaceColor
    property color accent: root.paged ? lyricSheet.pageInk : root.clearAccent
    property color accentInk: root.paged ? lyricSheet.pagePaper : root.clearAccentInk
    Behavior on ink { enabled: Appearance.animationsEnabled; ColorAnimation { duration: 820; easing.type: Easing.InOutSine } }
    Behavior on paper { enabled: Appearance.animationsEnabled; ColorAnimation { duration: 820; easing.type: Easing.InOutSine } }
    Behavior on accent { enabled: Appearance.animationsEnabled; ColorAnimation { duration: 820; easing.type: Easing.InOutSine } }
    Behavior on accentInk { enabled: Appearance.animationsEnabled; ColorAnimation { duration: 820; easing.type: Easing.InOutSine } }

    component Resize: NumberAnimation {
        duration: Appearance.animation.elementResize.duration
        easing.type: Appearance.animation.elementResize.type
        easing.bezierCurve: Appearance.animation.elementResize.bezierCurve
    }

    function toggleLyrics(): void {
        Config.setNestedValue("background.widgets.mediaControls.lyricsExpanded", !root.lyricsExpanded);
    }
    function nextStyle(): void {
        const order = LyricsProfiles.order;
        const current = order.indexOf(Config.options?.media?.lyricsStyle ?? "default");
        Config.setNestedValue("media.lyricsStyle", order[(current + 1) % order.length]);
    }

    StyledRectangularShadow {
        target: card
        visible: !Appearance.zzzEverywhere && (Appearance.angelEverywhere || (!Appearance.inirEverywhere && !Appearance.auroraEverywhere))
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: parent.width - Appearance.sizes.elevationMargin
        height: parent.height - Appearance.sizes.elevationMargin
        radius: Appearance.zzzEverywhere ? Appearance.zzz.panelRadius : Appearance.inirEverywhere ? Appearance.inir.roundingNormal : root.radius
        color: Appearance.zzzEverywhere ? Appearance.zzz.paper
            : Appearance.inirEverywhere ? ColorUtils.transparentize(playerBase.inirLayer1, 0.2)
            : Appearance.auroraEverywhere ? "transparent"
            : ColorUtils.transparentize(root.surfaceColor, 0.08)
        Behavior on color { enabled: Appearance.animationsEnabled; ColorAnimation { duration: 820; easing.type: Easing.InOutSine } }

        layer.enabled: true
        layer.effect: GE.OpacityMask {
            maskSource: Rectangle {
                width: card.width
                height: card.height
                radius: card.radius
            }
        }

        // The cover, blown up and out of focus, colours the card.
        Item {
            anchors.fill: parent
            visible: root.washed && !root.paged
            clip: true

            PlayerBackdrop {
                id: wash
                anchors.fill: parent
                source: playerBase.displayedArtFilePath
                scale: 1.15
                opacity: root.washStrength
                // Mostly a still picture, so the blur is drawn once and kept.
                layer.enabled: Appearance.effectsEnabled
                layer.effect: MultiEffect {
                    blurEnabled: true
                    blurMax: 64
                    blur: 1
                }
            }
        }

        ZzzGraphicPlate {
            anchors.fill: parent
            accentColor: root.accent
        }

        // ── Lyrics ───────────────────────────────────────────────────────
        Item {
            id: lyricStage
            // A page runs up behind the strip, so the card is one sheet.
            anchors {
                left: parent.left; right: parent.right; bottom: parent.bottom; top: parent.top
                topMargin: lyricSheet.paged ? 0 : strip.height
            }
            // The full view covers this card entirely; animating a lyric stage
            // nobody can see costs a frame's work for nothing, and hiding it
            // also drops this card's lyric subscription.
            visible: root.lyricsExpanded && !GlobalStates.mediaFullViewOpen
            clip: true

            PlayerLyrics {
                id: lyricSheet
                covered: GlobalStates.mediaFullViewOpen
                anchors.fill: parent
                // Lyrics that fill the area need no inset; the card's rounded
                // mask clips them.
                anchors.leftMargin: lyricSheet.kinetic ? 0 : 18
                anchors.rightMargin: lyricSheet.kinetic ? 0 : 18
                anchors.topMargin: lyricSheet.kinetic ? 0 : 10
                anchors.bottomMargin: lyricSheet.kinetic ? 0 : 14
                showPlaceholder: true
                pageTopInset: strip.height
                songTitle: StringUtils.cleanMusicTitle(playerBase.effectiveTitle)
                songArtist: playerBase.effectiveArtist
                songArt: playerBase.displayedArtFilePath
                songWay: playerBase.slideDirection
                textAlignment: Text.AlignHCenter
                baseSize: Appearance.font.pixelSize.normal
                activeScale: 1.18
                lineSpacing: 10
                activeColor: root.clearInk
                textColor: ColorUtils.applyAlpha(root.clearInk, 0.6)
                indicatorColor: root.clearAccent
            }

            HoverHandler { id: stageHover }

            // Kept off the lyrics until the pointer comes by.
            Rectangle {
                id: stageTools
                anchors { right: parent.right; bottom: parent.bottom; margins: 12 }
                readonly property bool shown: stageHover.hovered
                width: stageRow.implicitWidth + 8
                height: 40
                radius: height / 2
                color: root.paged ? root.paper : ColorUtils.transparentize(root.surfaceColor, 0.1)
                border.width: 1
                border.color: ColorUtils.applyAlpha(root.ink, 0.18)
                opacity: shown ? 1 : 0
                visible: opacity > 0
                transform: Translate { y: (1 - stageTools.opacity) * 10 }
                Behavior on opacity {
                    enabled: Appearance.animationsEnabled
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }

                Row {
                    id: stageRow
                    anchors.centerIn: parent
                    spacing: 2

                    PlayerVolume {
                        size: 32
                        ink: root.ink
                        paper: root.paper
                    }
                    PlayerTiming {
                        size: 32
                        ink: root.ink
                        paper: root.paper
                    }
                    PlayerIconButton {
                        size: 32
                        glyph: lyricSheet.style?.icon ?? "palette"
                        tip: Translation.tr("Lyric style: %1").arg(Translation.tr(lyricSheet.style?.label ?? ""))
                        ink: root.ink
                        paper: root.paper
                        onClicked: root.nextStyle()
                    }
                    PlayerIconButton {
                        size: 32
                        glyph: "keyboard_arrow_up"
                        iconSize: 20
                        tip: Translation.tr("Hide lyrics")
                        ink: root.ink
                        paper: root.paper
                        onClicked: root.toggleLyrics()
                    }
                    PlayerIconButton {
                        size: 32
                        glyph: "open_in_full"
                        iconSize: 15
                        tip: Translation.tr("Full view")
                        ink: root.ink
                        paper: root.paper
                        onClicked: GlobalStates.mediaFullViewOpen = true
                    }
                }
            }
        }

        // ── Player ───────────────────────────────────────────────────────
        Item {
            id: strip
            width: parent.width
            height: root.stripHeight
            Behavior on height { enabled: Appearance.animationsEnabled; Resize {} }

            // Keeps moving type off the strip, and fades out below it.
            Rectangle {
                width: parent.width
                height: parent.height + 16
                visible: root.paged
                gradient: Gradient {
                    GradientStop { position: 0.0; color: ColorUtils.applyAlpha(root.paper, 0.96) }
                    GradientStop { position: 0.8; color: ColorUtils.applyAlpha(root.paper, 0.96) }
                    GradientStop { position: 1.0; color: ColorUtils.applyAlpha(root.paper, 0) }
                }
            }

            // Visualizer, rising off the timeline behind the words.
            WaveVisualizer {
                visible: root.vizType === "wave" && root.vizPosition !== "none"
                anchors { left: cover.right; right: parent.right; bottom: parent.bottom }
                height: 18
                live: playerBase.effectiveIsPlaying
                points: root.visualizerPoints
                maxVisualizerValue: 1000
                smoothing: 3
                opacity: 0.3
                color: ColorUtils.transparentize(root.accent, 0.6)
            }
            CavaVisualizer {
                visible: root.vizType === "bars" && root.vizPosition !== "none"
                anchors { left: cover.right; right: parent.right; bottom: parent.bottom }
                height: 34
                opacity: 0.5
                live: playerBase.effectiveIsPlaying
                points: root.visualizerPoints
                maxVisualizerValue: 1000
                smoothing: 2
                barCount: 32
                barSpacing: 2
                barRadius: 2
                barMinHeight: 1
                colorLow: ColorUtils.transparentize(root.accent, 0.75)
                colorMed: ColorUtils.transparentize(root.accent, 0.65)
                colorHigh: ColorUtils.transparentize(root.accent, 0.5)
            }

            // Cover, set in from the card's edge, its corners following the card's.
            Item {
                id: cover
                readonly property real inset: 12
                readonly property real corner: Math.max(4, card.radius - inset)
                x: inset
                y: inset
                width: height
                height: root.lyricsExpanded ? strip.height - inset - 18 : strip.height - 2 * inset
                scale: coverArea.pressed ? 0.96 : coverArea.containsMouse ? 1.03 : 1
                Behavior on scale {
                    enabled: Appearance.animationsEnabled
                    NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: cover.corner
                    color: ColorUtils.applyAlpha(root.ink, 0.1)

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "music_note"
                        fill: 1
                        iconSize: Math.round(cover.height / 3)
                        color: ColorUtils.applyAlpha(root.ink, 0.6)
                        visible: playerBase.displayedArtFilePath === ""
                    }
                }

                PlayerArtwork {
                    anchors.fill: parent
                    visible: playerBase.displayedArtFilePath !== ""
                    artSource: playerBase.displayedArtFilePath
                    transitionKey: playerBase.mediaTransitionKey
                    downloaded: playerBase.downloaded
                    slideDirection: playerBase.slideDirection
                    artRadius: cover.corner
                    placeholderColor: "transparent"
                    iconColor: root.ink
                }

                MouseArea {
                    id: coverArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.canHaveLyrics ? root.toggleLyrics() : GlobalStates.mediaFullViewOpen = true
                }
            }

            // Name of the song. Collapsed, it has the top of the card to itself.
            Column {
                id: names
                anchors {
                    left: cover.right
                    right: root.lyricsExpanded ? transport.left : parent.right
                    leftMargin: 14
                    rightMargin: root.lyricsExpanded ? 10 : 16
                }
                y: root.lyricsExpanded ? Math.round(cover.y + (cover.height - height) / 2) : 14
                spacing: 1

                PlayerSongText {
                    width: parent.width
                    text: StringUtils.cleanMusicTitle(playerBase.effectiveTitle) || Translation.tr("Nothing playing")
                    song: playerBase.songKey
                    way: playerBase.slideDirection
                    pixelSize: root.lyricsExpanded ? Appearance.font.pixelSize.normal : Appearance.font.pixelSize.larger
                    weight: Font.DemiBold
                    color: root.ink
                }
                PlayerSongText {
                    width: parent.width
                    // Gives way to the time while the timeline is in hand.
                    text: root.lyricsExpanded && timeline.engaged ? root.timeText : playerBase.effectiveArtist
                    visible: text !== ""
                    song: playerBase.songKey
                    way: playerBase.slideDirection
                    pixelSize: Appearance.font.pixelSize.small
                    features: ({ "tnum": 1 })
                    color: ColorUtils.applyAlpha(root.ink, 0.72)
                }
            }

            Row {
                id: transport
                spacing: root.lyricsExpanded ? 2 : 6
                x: root.lyricsExpanded ? strip.width - width - 12 : cover.x + cover.width + 8
                y: root.lyricsExpanded ? Math.round(cover.y + (cover.height - height) / 2) : strip.height - height - 32

                PlayerIconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 34
                    iconSize: 21
                    glyph: "skip_previous"
                    ink: root.ink
                    paper: root.paper
                    enabled: playerBase.effectiveCanGoPrevious
                    onClicked: playerBase.previous()
                }
                PlayerIconButton {
                    size: 42
                    iconSize: 23
                    solid: true
                    glyph: playerBase.effectiveIsPlaying ? "pause" : "play_arrow"
                    ink: root.accent
                    paper: root.accentInk
                    onClicked: playerBase.togglePlaying()
                }
                PlayerIconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 34
                    iconSize: 21
                    glyph: "skip_next"
                    ink: root.ink
                    paper: root.paper
                    enabled: playerBase.effectiveCanGoNext
                    onClicked: playerBase.next()
                }
            }

            PlayerVolume {
                id: volume
                visible: !root.lyricsExpanded && MprisController.canChangeVolume
                z: 1
                size: 34
                ink: root.ink
                paper: root.paper
                fill: root.accent
                // The level comes out over the two buttons beside it, or, next to
                // only one, over the gap on its other side.
                toRight: root.canHaveLyrics
                reach: 72
                x: toRight ? sideButtons.x - size : sideButtons.x - width
                anchors.verticalCenter: transport.verticalCenter
            }
            Row {
                id: sideButtons
                visible: !root.lyricsExpanded
                spacing: 2
                opacity: volume.visible && volume.toRight ? 1 - volume.open : 1
                enabled: opacity > 0.5
                anchors { right: parent.right; rightMargin: 12; verticalCenter: transport.verticalCenter }

                PlayerIconButton {
                    size: 34
                    visible: root.canHaveLyrics
                    glyph: "lyrics"
                    tip: Translation.tr("Show lyrics")
                    ink: root.ink
                    paper: root.paper
                    onClicked: root.toggleLyrics()
                }
                PlayerIconButton {
                    size: 34
                    glyph: "open_in_full"
                    iconSize: 16
                    tip: Translation.tr("Full view")
                    ink: root.ink
                    paper: root.paper
                    onClicked: GlobalStates.mediaFullViewOpen = true
                }
            }

            // Collapsed, the timeline runs under the buttons with its times; with
            // lyrics open it closes off the strip.
            PlayerTimeline {
                id: timeline
                anchors {
                    left: root.lyricsExpanded ? parent.left : cover.right
                    right: parent.right
                    bottom: parent.bottom
                    leftMargin: root.lyricsExpanded ? cover.inset : 14 + elapsed.width + 8
                    rightMargin: root.lyricsExpanded ? cover.inset : 16 + total.width + 8
                    bottomMargin: root.lyricsExpanded ? 1 : 9
                }
                height: 14
                thickness: 3
                activeThickness: 5
                position: playerBase.effectivePosition
                length: playerBase.effectiveLength
                canSeek: playerBase.effectiveCanSeek
                isPlaying: playerBase.effectiveIsPlaying
                ink: root.ink
                fill: root.accent
                onSeekRequested: seconds => playerBase.seek(seconds)
            }
            StyledText {
                id: elapsed
                visible: !root.lyricsExpanded
                anchors { left: cover.right; leftMargin: 14; verticalCenter: timeline.verticalCenter }
                text: StringUtils.friendlyTimeForSeconds(timeline.previewPosition)
                font.pixelSize: Appearance.font.pixelSize.smallest
                font.family: Appearance.font.family.numbers
                color: ColorUtils.applyAlpha(root.ink, 0.72)
            }
            StyledText {
                id: total
                visible: !root.lyricsExpanded
                anchors { right: parent.right; rightMargin: 16; verticalCenter: timeline.verticalCenter }
                text: StringUtils.friendlyTimeForSeconds(playerBase.effectiveLength)
                font.pixelSize: Appearance.font.pixelSize.smallest
                font.family: Appearance.font.family.numbers
                color: ColorUtils.applyAlpha(root.ink, 0.72)
            }
        }

        // Edge, over everything the card holds.
        Rectangle {
            anchors.fill: parent
            radius: card.radius
            color: "transparent"
            border.width: Appearance.zzzEverywhere ? Appearance.zzz.borderThick : 1
            border.color: Appearance.zzzEverywhere ? Appearance.zzz.hairlineStrong
                : Appearance.inirEverywhere ? Appearance.inir.colBorder
                : ColorUtils.applyAlpha(root.ink, 0.14)
        }
    }

    readonly property string timeText: StringUtils.friendlyTimeForSeconds(timeline.engaged && !timeline.dragging
            ? timeline.pointed : timeline.previewPosition)
        + " / " + StringUtils.friendlyTimeForSeconds(playerBase.effectiveLength)
}
