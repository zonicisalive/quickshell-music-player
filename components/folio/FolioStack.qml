pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// The song as a tower: its rows stand out from a lit post like the steps of a
// winding stair, each turned a little further round than the last. Seen whole
// from outside, or from close by with one row facing the viewer.
Item {
    id: stack
    anchors.fill: parent
    required property var page
    required property color ink
    // Rows of the song, from line `from` to line `to`: { line, first, words,
    // size, tall, w, y, side, turned }.
    property int from: 0
    property int to: 0
    readonly property real reach: Math.min(width * 0.78, height * 1.25) * Math.min(1.2, page.textScale)
    readonly property real post: reach * 0.07
    readonly property real twist: 27
    property var rows: []
    onReachChanged: if (stack.rows.length > 0 || stack.away === 1) Qt.callLater(stack.build)
    function build(): void {
        // Put off till after the page has gone.
        if (!stack.page?.wordsFor)
            return;
        const out = [];
        let y = 0, side = -1;
        for (let line = Math.max(0, stack.from); line <= Math.min(stack.page.lines.length - 1, stack.to); line++) {
            const words = stack.page.wordsFor(line);
            if (words.length === 0)
                continue;
            side = -side;
            const ems = words.map(word => stack.page.room("heavy", word));
            for (const piece of Folio.pieces(ems, 7.6, 0.28)) {
                const size = Math.min(stack.reach * 0.22, stack.reach / Math.max(0.5, piece.width));
                const spots = [];
                let x = 0;
                for (let i = piece.first; i <= piece.last; i++) {
                    spots.push(x);
                    x += (ems[i] + 0.28) * size;
                }
                const w = piece.width * size, tall = size * 1.12;
                const rtl = Folio.isRtl(words);
                out.push({ line: line, first: piece.first, words: words.slice(piece.first, piece.last + 1), size: size, w: w, tall: tall,
                    spots: rtl ? spots.map((spot, k) => w - spot - ems[piece.first + k] * size) : spots,
                    y: y + tall / 2, side: side, turned: out.length * stack.twist });
                y += tall;
            }
        }
        stack.rows = out;
    }

    function said(words: var): string {
        return stack.page.shape("heavy", words.map(word => word.text).join(" "));
    }

    // The row in front, and the words sung of the song so far.
    property int front: 0
    property int line: 0
    property int sung: 0
    // 0 close by, 1 the whole tower.
    property real away: 0
    // Turned further round, in degrees.
    property real spin: 0
    property real middleX: width / 2
    // How far it runs above and below the row in front.
    property int span: away > 0.02 ? 13 : 5

    readonly property var facing: rows[front] ?? null
    component Swing: Behavior {
        enabled: Appearance.animationsEnabled && stack.rows.length > 0
        SpringAnimation { spring: 1.6; damping: 0.25; epsilon: 0.02 }
    }
    property real turned: facing?.turned ?? 0
    Swing on turned {}
    property real level: facing?.y ?? 0
    Swing on level {}
    property real out: (facing?.side ?? 1) * (post + (facing?.w ?? 0) / 2)
    Swing on out {}

    FolioSpace {
        id: room
        readonly property real sway: Math.min(1.4, stack.page.moveStrength)
        readonly property real angle: stack.turned * Math.PI / 180
        distance: Math.max(stack.width, stack.height) * 1.05
        middleX: stack.width / 2 + (stack.middleX - stack.width / 2) * stack.away
        aimX: Math.cos(angle) * stack.out * (1 - stack.away)
        aimZ: -Math.sin(angle) * stack.out * (1 - stack.away)
        aimY: stack.level
        yaw: -stack.turned + stack.spin + 9 * sway * Math.sin(stack.page.clock * 0.42) * (1 - stack.away)
        pitch: (-5 + 5 * Math.sin(stack.page.clock * 0.31) * sway) * (1 - stack.away) - 9 * stack.away
        roll: -4 * (stack.facing?.side ?? 1) * (1 - stack.away)
        Behavior on roll { enabled: Appearance.animationsEnabled; SpringAnimation { spring: 1.2; damping: 0.25; epsilon: 0.02 } }
        zoom: (0.98 - 0.56 * stack.away) * (1 + 0.025 * stack.page.pulse)

        // ── The post, and threads the rows hang by ───────────────────────
        Repeater {
            model: [
                { x: 0, z: 0, wide: 1.5, alpha: 0 }, { x: -0.62, z: 0, wide: 0.16, alpha: 0.55 }, { x: 0.62, z: 0, wide: 0.3, alpha: 0.85 },
                { x: 0.1, z: 0, wide: 0.05, alpha: 0.35 },
                { x: 9, z: 3, wide: 0, alpha: 0.3 }, { x: -8, z: 6, wide: 0, alpha: 0.3 }
            ]
            FolioPlane {
                id: pillar
                required property var modelData
                space: room
                readonly property bool hung: modelData.wide === 0
                readonly property real a: (hung ? 0 : -room.yaw) * Math.PI / 180
                width: hung ? 1.2 : modelData.wide * stack.post
                height: stack.height * 4
                place: Folio.chain([
                    Folio.moved(stack.post * (modelData.x * Math.cos(a) + modelData.z * Math.sin(a)), stack.level, stack.post * (modelData.z * Math.cos(a) - modelData.x * Math.sin(a))),
                    Folio.turnedY(-room.yaw)])
                Rectangle {
                    anchors.fill: parent
                    visible: pillar.modelData.alpha > 0
                    antialiasing: true
                    color: stack.ink
                    opacity: pillar.modelData.alpha
                }
                // Light between its two edges.
                Rectangle {
                    anchors.fill: parent
                    visible: pillar.modelData.alpha === 0
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#00ffffff" }
                        GradientStop { position: 0.5; color: stack.ink.hslLightness > 0.5 ? "#50ffffff" : "#c0ffffff" }
                        GradientStop { position: 1; color: "#00ffffff" }
                    }
                }
            }
        }

        // ── The other side ───────────────────────────────────────────────
        // Across the post from every row stands one from another part of the
        // song, so there are as many on either hand.
        Repeater {
            model: stack.rows

            FolioPlane {
                id: twin
                required property var modelData
                required property int index
                readonly property var other: stack.rows[(index + Math.floor(stack.rows.length / 2) + 1) % stack.rows.length] ?? modelData
                readonly property int off: Math.abs(stack.front - index)
                readonly property real a: modelData.turned * Math.PI / 180
                readonly property real far: -modelData.side * (stack.post + other.w / 2)
                // From close by there is only room to see it on a wide page.
                readonly property bool near: !!stack && off <= stack.span && (stack.away > 0.02 || (off < 4 && stack.width > stack.height * 1.4))
                readonly property real close: near ? room.nearness(Math.cos(a) * far * 1.6, modelData.y, -Math.sin(a) * far * 1.6) : 0
                space: near ? room : null
                visible: near && opacity > 0.01
                width: other.w
                height: modelData.tall
                place: Folio.chain([Folio.moved(0, modelData.y, 0), Folio.turnedY(modelData.turned), Folio.moved(far, 0, 0)])
                opacity: !stack ? 0 : Math.min(1, (stack.span + 1 - off) / 4) * Math.max(0, Math.min(1, (0.45 - close) / 0.25)) * (0.2 + 0.6 * stack.away)
                FolioText {
                    page: stack.page
                    face: "heavy"
                    size: Math.min(twin.other.size, twin.height / 1.12)
                    text: twin.near ? stack.said(twin.other.words) : ""
                    width: twin.width
                    height: twin.height
                    horizontalAlignment: twin.modelData.side > 0 ? Text.AlignRight : Text.AlignLeft
                    tone: stack.ink
                }
                Rectangle {
                    y: twin.height * 0.93
                    width: twin.width
                    height: 1
                    antialiasing: true
                    color: stack.ink
                    opacity: 0.4
                }
            }
        }

        // ── The rows ─────────────────────────────────────────────────────
        Repeater {
            model: stack.rows

            FolioPlane {
                id: step
                required property var modelData
                required property int index
                readonly property int behind: stack.front - index
                readonly property bool near: behind <= stack.span && behind >= (stack.away > 0.02 ? -stack.span : -2)
                readonly property bool own: modelData.line === stack.line
                readonly property int sung: modelData.line < stack.line ? 99 : own ? stack.sung - modelData.first : 0
                readonly property real a: modelData.turned * Math.PI / 180
                readonly property real far: modelData.side * (stack.post + modelData.w / 2)
                readonly property real close: near ? room.nearness(Math.cos(a) * far * 1.6, modelData.y, -Math.sin(a) * far * 1.6) : 0
                // Out of sight it isn't to follow the view either.
                space: near ? room : null
                width: modelData.w
                height: modelData.tall
                visible: near && opacity > 0.01
                place: Folio.chain([Folio.moved(0, modelData.y, 0), Folio.turnedY(modelData.turned), Folio.moved(far, 0, 0)])
                z: Math.round(close * 12)
                property real rest: behind === 0 ? 1 : behind > 0 ? 0.42 : behind === -1 ? 0.28 : 0.1
                Behavior on rest { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 220 } }
                opacity: !stack ? 0 : Math.min(1, (stack.span + 1 - Math.abs(behind)) / 4) * Math.max(0, Math.min(1, (0.45 - close) / 0.25))
                    * (behind === 0 ? rest : rest + (0.86 - rest) * stack.away)

                // The step it stands on.
                Rectangle {
                    x: step.modelData.side > 0 ? -stack.post : 0
                    y: step.height * 0.93
                    width: step.width + stack.post
                    height: 1
                    antialiasing: true
                    color: stack.ink
                    opacity: 0.4
                }
                // Rows that aren't being sung are all of a piece.
                FolioText {
                    visible: !step.own
                    page: stack.page
                    face: "heavy"
                    size: step.modelData.size
                    text: step.own || !step.near ? "" : stack.said(step.modelData.words)
                    width: step.width
                    height: step.height
                    horizontalAlignment: Text.AlignHCenter
                    tone: stack.ink
                }
                Repeater {
                    model: step.near && step.own ? step.modelData.words : []
                    FolioText {
                        required property var modelData
                        required property int index
                        page: stack.page
                        face: "heavy"
                        size: step.modelData.size
                        text: stack.page.shape("heavy", modelData.text)
                        x: step.modelData.spots[index] ?? 0
                        height: step.height
                        sungWord: modelData
                        tone: stack.ink
                        opacity: index < step.sung || stack.away > 0.5 ? 1 : 0.25
                        Behavior on opacity { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 150 } }
                    }
                }
            }
        }
    }
}
