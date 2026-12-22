pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "../../common"
import "../../services"
import "folio.js" as Folio

// What the page shows while nobody is singing: the song's title at the start,
// and in longer breaks its cover printed in the page's ink, moving with the
// music. A line somewhere on it runs out as the singing gets near.
FolioScene {
    id: scene
    // "title" | "tower" | "disc" | "print" | "bars"
    property string look: "title"
    // 0..1 to the next line; under 0 when there is none.
    readonly property real progress: page.restProgress
    leaveDuration: 420

    // What it says stays this song's when the page is on to the next.
    property string title: ""
    property string byline: ""
    property string art: ""
    property string notice: ""
    function take(): void {
        if (scene.leaving || scene.page.songDue)
            return;
        scene.title = scene.page.songTitle;
        scene.byline = scene.page.songArtist;
        scene.notice = scene.page.wordless
            ? Translation.tr("No synced lyrics") : scene.page.waiting ? Translation.tr("Matching lyrics") : "";
        scene.art = scene.page.songArt;
    }
    Component.onCompleted: scene.take()
    Connections {
        target: scene.page
        function onSongTitleChanged(): void { Qt.callLater(scene.take); }
        function onSongArtistChanged(): void { Qt.callLater(scene.take); }
        function onSongArtChanged(): void { Qt.callLater(scene.take); }
        function onWordlessChanged(): void { Qt.callLater(scene.take); }
        function onWaitingChanged(): void { Qt.callLater(scene.take); }
    }

    property real enter: Appearance.animationsEnabled ? 0 : 1
    // Until the page has brought it into view.
    property int delay: 0
    SequentialAnimation on enter {
        running: Appearance.animationsEnabled
        PauseAnimation { duration: scene.delay }
        NumberAnimation { from: 0; to: 1; duration: scene.look === "title" ? 700 : 1100; easing.type: Easing.OutCubic }
    }

    function departure(): var {
        return scene.look === "disc"
            ? { x: record.x - record.width * 0.06, y: record.y - record.width * 0.06, w: record.width * 1.12, h: record.width * 1.12,
                angle: 0, radius: 1, ink: 0.026, alpha: 1 } : null;
    }
    function arrival(): var { return scene.departure(); }

    // ── Title ────────────────────────────────────────────────────────────
    Item {
        id: card
        visible: scene.look === "title"
        readonly property var titleWords: Folio.breakLongRuns(
            scene.title.split(/\s+/).filter(part => part !== "").slice(0, 12).map(part => ({ t: 0, d: 0, text: part })))
        readonly property var layout: Folio.fit(
            titleWords.map(word => scene.page.em("heavy", word.text)),
            scene.width * 0.84, scene.height * 0.56,
            { gap: 0.28, lead: 1.02, rtl: Folio.isRtl(titleWords), maxSize: scene.height * 0.3 })
        readonly property real small: Math.max(13, Math.min(scene.height * 0.065, scene.width * 0.04))
        width: scene.width * 0.84
        height: layout.height + small * 2.4
        anchors.centerIn: parent
        opacity: 1 - scene.leaveT

        Repeater {
            model: card.visible ? card.titleWords : []

            // Each word rises out of its own line.
            Item {
                id: word
                required property var modelData
                required property int index
                readonly property var spot: card.layout.words[index] ?? scene.nowhere
                readonly property real t: Math.max(0, Math.min(1, scene.enter * (1 + card.titleWords.length * 0.14) - index * 0.14))
                x: spot.x
                y: spot.y - scene.leaveT * scene.height * 0.1 * (1 + index * 0.3)
                width: spot.w
                height: spot.h
                clip: t < 1
                visible: t > 0

                FolioText {
                    id: label
                    page: scene.page
                    face: "heavy"
                    size: word.spot.size
                    text: scene.page.shape("heavy", word.modelData.text)
                    y: word.height * (1 - word.t)
                    height: word.height
                    tone: scene.ink
                    transform: FolioSway {
                        page: scene.page; seed: word.index; size: word.spot.size * 0.8
                        w: label.width; h: label.height
                    }
                }
            }
        }
        Rectangle {
            id: rule
            y: card.layout.height + card.small * 0.7
            width: parent.width * scene.enter
            height: 1
            color: Qt.alpha(scene.ink, 0.3)
        }
        Rectangle {
            anchors.verticalCenter: rule.verticalCenter
            visible: scene.progress >= 0
            width: card.width * Math.min(scene.enter, scene.progress)
            height: 3
            color: scene.ink
        }
        FolioText {
            page: scene.page
            face: "serif"
            size: card.small
            text: scene.byline
            y: card.layout.height + card.small * 1.1
            width: parent.width
            elide: Text.ElideRight
            tone: scene.ink
            opacity: scene.enter
        }
        FolioTag {
            page: scene.page
            text: scene.notice
            visible: text !== ""
            ink: scene.ink
            paper: scene.paper
            size: card.small * 0.8
            y: -height - card.small * 0.6
            open: Math.max(0, scene.enter * 1.6 - 0.6)
        }
    }

    // ── Tower ────────────────────────────────────────────────────────────
    // Lyrics are here: all of them, turning, with the song's name on a flag.
    Loader {
        anchors.fill: parent
        active: scene.look === "tower"
        opacity: Math.min(1, scene.enter * 1.5) * (1 - scene.leaveT * scene.leaveT)
        sourceComponent: Item {
            FolioStack {
                id: tower
                page: scene.page
                ink: scene.ink
                from: 0
                to: 26
                span: 15
                line: -1
                front: Math.min(9, rows.length - 1)
                away: 1 - 0.45 * scene.leaveT
                spin: scene.page.clock * 11 + 90 * (1 - scene.enter) - 100 * scene.leaveT
                middleX: scene.width * 0.42
                Component.onCompleted: build()
            }
            Item {
                id: flag
                readonly property real size: Math.max(12, Math.min(scene.height * 0.05, scene.width * 0.034))
                readonly property real room: scene.width * 0.5
                x: scene.width * 0.42 + tower.post * 0.3
                y: scene.height * 0.1
                opacity: 1 - Math.min(1, scene.leaveT * 2)
                Rectangle {
                    y: found.height
                    width: Math.min(flag.room, Math.max(found.width, by.implicitWidth, name.implicitWidth) + flag.size * 1.6)
                    height: name.y + name.height + flag.size * 0.3 - y
                    color: scene.paper
                    opacity: found.open
                }
                FolioTag {
                    id: found
                    page: scene.page
                    text: Translation.tr("Lyrics found")
                    ink: scene.ink
                    paper: scene.paper
                    size: flag.size
                    // To the edge of the page.
                    width: scene.width * 1.1 - flag.x
                    open: Math.max(0, scene.enter * 1.5 - 0.5)
                }
                FolioText {
                    id: by
                    page: scene.page
                    face: "plain"
                    size: flag.size * 0.86
                    text: scene.byline
                    x: flag.size * 0.55
                    y: found.height + flag.size * 0.35
                    width: flag.room - flag.size
                    elide: Text.ElideRight
                    tone: scene.ink
                    opacity: found.open
                }
                FolioText {
                    id: name
                    page: scene.page
                    face: "heavy"
                    size: flag.size * 1.15
                    text: scene.page.shape("heavy", scene.title)
                    x: flag.size * 0.55
                    y: by.y + by.height + flag.size * 0.1
                    width: flag.room - flag.size
                    elide: Text.ElideRight
                    tone: scene.ink
                    opacity: found.open
                }
            }
        }
    }

    // ── Cover ────────────────────────────────────────────────────────────
    Image {
        id: cover
        visible: false
        source: ["title", "tower"].includes(scene.look) ? "" : scene.art
        sourceSize.width: 384
        sourceSize.height: 384
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        width: 384
        height: 384
    }

    Item {
        id: record
        visible: scene.look === "disc"
        width: Math.round(Math.min(scene.width, scene.height) * 0.72)
        height: width
        x: (scene.width - width) / 2
        y: (scene.height - height) / 2
        scale: (0.86 + 0.14 * scene.enter) * (1 + 0.05 * scene.page.pulse)

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: 1 - scene.leaveT
            ShapePath {
                strokeColor: Qt.alpha(scene.ink, 0.25)
                strokeWidth: 1
                fillColor: "transparent"
                PathAngleArc { centerX: record.width / 2; centerY: record.width / 2; radiusX: record.width * 0.56; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
            }
            ShapePath {
                strokeColor: scene.ink
                strokeWidth: Math.max(2, record.width * 0.014)
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                PathAngleArc { centerX: record.width / 2; centerY: record.width / 2; radiusX: record.width * 0.56; radiusY: radiusX; startAngle: -90; sweepAngle: 360 * Math.max(0, scene.progress) }
            }
        }
    }

    ShaderEffect {
        id: printed
        readonly property bool round: scene.look === "disc"
        visible: !["title", "tower"].includes(scene.look) && cover.status === Image.Ready
        // Past the edges, so the camera never shows the end of the print.
        x: round ? record.x : -scene.width * 0.06
        y: round ? record.y : -scene.page.stageTop - scene.height * 0.06
        width: round ? record.width : scene.width * 1.12
        height: round ? record.height : scene.page.height + scene.height * 0.12
        scale: round ? record.scale : 1
        opacity: (round ? 1 : 0.82) * (1 - scene.leaveT)
        fragmentShader: "halftone.qsb"

        property var source: cover
        property color ink: scene.ink
        property size size: Qt.size(width, height)
        property real cell: Math.max(4, Math.min(width, height) / (round ? 46 : 58))
        property real inverse: scene.dark ? 1 : 0
        property real reveal: scene.enter * (1 - scene.leaveT * 0.6)
        property real pulse: scene.page.pulse
        property real disc: round ? 1 : 0
        property real bars: scene.look === "bars" ? 7 : 0
        property real shift: (1 - scene.enter) * 0.5 + Math.sin(scene.page.clock * 0.5) * 0.09
            + scene.page.pulse * 0.03 + scene.leaveT * 0.6
        property real turn: round ? scene.page.clock * 0.35 : 0
        property real zoom: 1.08 + (round ? 0 : 0.12 * (1 + Math.sin(scene.page.clock * 0.18)) / 2)
    }

    // Full-page prints count down along the foot of the page.
    Rectangle {
        visible: (scene.look === "print" || scene.look === "bars") && scene.progress >= 0
        anchors { left: parent.left; bottom: parent.bottom }
        width: scene.width * Math.max(0, scene.progress)
        height: Math.max(3, scene.height * 0.012)
        color: scene.ink
        opacity: 1 - scene.leaveT
    }
}
