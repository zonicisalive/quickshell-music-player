pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Words of a line set solid: block capitals in rows that all run the full width
// and together fill the height, drawn out tall or pressed flat to do it. With
// `bars`, every row lies on a strip that fills with ink up to the word being sung.
Item {
    id: rows
    required property var scene
    // Kept once they are known: on the way out the scene is taken away first.
    property var held: null
    property var page: null
    property var words: []
    readonly property int sung: rows.held?.sung ?? 0
    function keep(): void {
        if (!rows.scene || rows.held)
            return;
        rows.words = rows.scene.words;
        rows.page = rows.scene.page;
        rows.held = rows.scene;
    }
    onSceneChanged: rows.keep()
    Component.onCompleted: rows.keep()
    // Which of the line's words, from `first` up to `last`.
    property int first: 0
    property int last: words.length - 1
    property color tone: held?.ink ?? "black"
    // What the words show in on a filled bar.
    property color back: held?.paper ?? "white"
    property bool bars: false
    property real space: height * 0.03
    property real faint: 0.38
    // The longest word in the cover's colour.
    property bool accents: false
    // Whether words to notice are in it; not on something of that colour.
    property bool keys: true
    // Kept free at either end of the rows.
    property real inset: 0
    // 0 in place, 1 still out at the sides, -1 out at the other ones.
    property real apart: 0
    // All to the same side, one line pushing the other along.
    property bool together: false

    readonly property real gap: 0.24
    readonly property bool rtl: Folio.isRtl(rows.words)
    readonly property real margin: rows.bars ? height * 0.028 : 0
    readonly property var parts: {
        const page = rows.page, W = rows.width - rows.margin * 3 - rows.inset * 2, H = rows.height;
        if (!page)
            return [];
        const words = rows.words.slice(rows.first, rows.last + 1);
        if (words.length === 0 || W <= 0 || H <= 0)
            return [];
        const ems = words.map(word => page.em("heavy", word.text));
        let best = null;
        for (let count = 1; count <= Math.min(words.length, 6); count++) {
            const free = H - rows.space * (count - 1) - rows.margin * 2 * count;
            const list = Folio.balance(ems, rows.gap, count).map(row => {
                let span = -rows.gap;
                for (let i = row[0]; i <= row[1]; i++)
                    span += ems[i] + rows.gap;
                const ink = page.inkBox("heavy", words.slice(row[0], row[1] + 1).map(word => word.text).join(" "));
                const size = Math.min(W / Math.max(0.3, span), free * 0.7 / Math.max(0.3, ink.tall));
                return { first: row[0], last: row[1], size: size, span: span * size, top: ink.top * size, tall: ink.tall * size };
            });
            const tall = list.reduce((sum, row) => sum + row.tall, 0);
            const squat = free / Math.max(1, tall);
            // Letters look best near their own shape, and better tall than flat.
            let off = squat > 1 ? Math.log(squat) : -1.6 * Math.log(squat);
            // A letter alone in a row would be a pillar.
            if (count > 1 && list.some(row => row.span < row.size * 1.3))
                off += 2;
            if (!best || off < best.off)
                best = { off: off, list: list, squat: Math.max(0.6, Math.min(1.9, squat)) };
        }
        const total = best.list.reduce((sum, row) => sum + row.tall * best.squat + rows.margin * 2, rows.space * (best.list.length - 1));
        let y = (H - total) / 2;
        for (const row of best.list) {
            row.squat = best.squat;
            row.h = row.tall * best.squat + rows.margin * 2;
            row.y = y;
            let x = (rows.width - row.span) / 2;
            row.words = [];
            for (let i = row.first; i <= row.last; i++) {
                const w = ems[i] * row.size;
                row.words.push({ place: rows.first + i, x: rows.rtl ? rows.width - x - w : x, w: w });
                x += w + rows.gap * row.size;
            }
            y += row.h + rows.space;
        }
        return best.list;
    }

    // Where a word is, or the whole strip it lies on, for a scene that has this in
    // its middle, turned by `lean`: a shape to hand on to the next scene.
    function shapeOf(place: int, whole: bool, lean: real): var {
        const part = rows.parts.find(row => place >= row.first && place <= row.last);
        const word = part?.words.find(word => word.place === place);
        if (!word || !rows.held)
            return null;
        const pad = part.size * 0.05, w = whole ? rows.width : word.w + 2 * pad;
        const dx = (whole ? 0 : word.x - pad) + w / 2 - rows.width / 2, dy = part.y + part.h / 2 - rows.height / 2;
        const a = lean * Math.PI / 180;
        return { x: rows.held.width / 2 + dx * Math.cos(a) - dy * Math.sin(a) - w / 2,
                 y: rows.held.height / 2 + dx * Math.sin(a) + dy * Math.cos(a) - part.h / 2,
                 w: w, h: part.h, angle: lean, radius: 0, ink: 1, alpha: 1 };
    }
    // Whether the block of the last scene lands on the first word here.
    property bool catches: false
    readonly property bool bare: rows.catches && (rows.held?.awaiting ?? false)

    readonly property int longest: {
        let best = -1, most = 3;
        for (let i = rows.first; i <= rows.last && i < rows.words.length; i++) {
            const letters = Array.from(rows.words[i].text).length;
            if (letters > most) {
                most = letters;
                best = i;
            }
        }
        return best;
    }

    Repeater {
        model: rows.parts

        Item {
            id: row
            required property var modelData
            required property int index
            readonly property int side: index % 2 || rows.together ? 1 : -1
            // The strips take turns in the cover's colour.
            readonly property color fill: (index + (rows.held?.lineIndex ?? 0)) % 3 === 1 ? rows.page.accentFor(rows.tone) : rows.tone
            // How far along the row the singing is.
            readonly property real reached: {
                let to = 0;
                for (const word of row.modelData.words) {
                    if (word.place < rows.sung)
                        to = rows.rtl ? rows.width - word.x : word.x + word.w;
                }
                if (row.modelData.words[row.modelData.words.length - 1].place < rows.sung)
                    return rows.width;
                return to > 0 ? to + rows.gap * row.modelData.size / 2 : 0;
            }
            property real along: reached
            Behavior on along { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 60; easing.type: Easing.OutCubic } }
            width: rows.width
            height: modelData.h
            x: side * rows.apart * rows.width * (1.1 + 0.2 * index)
            y: modelData.y

            Rectangle {
                visible: rows.bars
                anchors.fill: parent
                color: Qt.alpha(row.fill, 0.13)
                antialiasing: true
            }
            Rectangle {
                visible: rows.bars && row.along > 0
                x: rows.rtl ? parent.width - width : 0
                width: row.along
                height: parent.height
                color: row.fill
                antialiasing: true
            }

            Repeater {
                model: row.modelData.words

                Item {
                    id: word
                    required property var modelData
                    readonly property var said: rows.words[modelData.place]
                    readonly property bool lit: modelData.place < rows.sung
                    // 1 as it is hit, ringing out to 0.
                    property real hit: 0
                    onLitChanged: if (lit && Appearance.animationsEnabled) strike.restart()
                    SpringAnimation { id: strike; target: word; property: "hit"; from: 1; to: 0; spring: 6; damping: 0.25; epsilon: 0.005 }
                    x: modelData.x
                    y: row.height / 2
                    width: modelData.w

                    FolioText {
                        id: letters
                        page: rows.page
                        face: "heavy"
                        size: row.modelData.size
                        text: rows.page.shape("heavy", word.said?.text ?? "")
                        y: -row.modelData.top - row.modelData.tall / 2 - baselineOffset
                        tone: rows.bars ? (word.lit ? rows.back : rows.tone)
                            : (rows.keys && word.said?.key) || (rows.accents && word.modelData.place === rows.longest) ? rows.page.accentFor(rows.tone) : rows.tone
                        opacity: rows.bare && word.modelData.place === rows.first ? 0 : word.lit ? 1 : rows.faint
                        transform: Scale {
                            origin.x: word.width / 2
                            origin.y: row.modelData.top + row.modelData.tall / 2 + letters.baselineOffset
                            xScale: 1 + 0.05 * word.hit
                            yScale: row.modelData.squat * (1 + 0.14 * word.hit)
                        }
                    }
                }
            }
            Loader {
                active: rows.catches && row.index === 0
                sourceComponent: FolioCatch {
                    readonly property var spot: row.modelData.words[0]
                    readonly property real pad: rows.bars ? 0 : row.modelData.size * 0.05
                    scene: rows.held
                    rtl: rows.rtl
                    x: rows.bars ? 0 : spot.x - pad
                    width: rows.bars ? rows.width : spot.w + 2 * pad
                    height: row.height
                    color: rows.held?.shapeTone ?? "black"
                }
            }
        }
    }
}
