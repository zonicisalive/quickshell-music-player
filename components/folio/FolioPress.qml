pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Press: rows of block capitals packed from edge to edge. The word being sung
// swells and squeezes the others of its row against the sides; they spring back
// as the next one takes over.
FolioScene {
    id: scene
    readonly property bool rtl: Folio.isRtl(words)
    readonly property var ems: words.map(word => page.em("heavy", word.text))
    readonly property real boxW: width * Math.min(0.92, page.fill * 1.04)
    readonly property real gap: 0.24
    // { first, last, size, top, tall }: as wide as the box, and the sizes brought
    // down together if the rows don't fit under each other.
    readonly property var rows: {
        const count = Math.max(1, Math.min(words.length, 5, Math.round(ems.reduce((sum, em) => sum + em + gap, 0) / 6.4)));
        const list = Folio.balance(ems, gap, count).map(row => {
            let span = 0;
            for (let i = row[0]; i <= row[1]; i++)
                span += scene.ems[i] + scene.gap;
            const size = Math.min(scene.height * 0.42, scene.boxW / Math.max(0.6, span - scene.gap));
            const ink = scene.page.inkBox("heavy", scene.words.slice(row[0], row[1] + 1).map(word => word.text).join(" "));
            return { first: row[0], last: row[1], size: size, top: ink.top, ink: ink.tall };
        });
        const space = scene.height * 0.035;
        const tall = list.reduce((sum, row) => sum + row.ink * row.size, space * (list.length - 1));
        // Only the height gives way, so every row still fills the width.
        const squat = Math.min(1.25, scene.height * scene.page.fill * 0.92 / Math.max(1, tall));
        let y = (scene.height - tall * squat) / 2;
        for (const row of list) {
            row.y = y;
            row.squat = squat;
            row.tall = row.ink * row.size * squat;
            y += row.tall + space * squat;
        }
        return list;
    }
    leaveDuration: 240
    shapeTone: longest === 0 ? page.accentFor(ink) : ink
    function shapeOf(place: int): var {
        const row = rows.find(row => place >= row.first && place <= row.last);
        if (!row)
            return null;
        let whole = -gap * row.size, before = 0;
        for (let i = row.first; i <= row.last; i++) {
            whole += (ems[i] + gap) * row.size;
            if (i < place)
                before += (ems[i] + gap) * row.size;
        }
        const pad = row.size * 0.05, w = ems[place] * row.size, x = (width - whole) / 2 + (rtl ? whole - before - w : before);
        return { x: x - pad, y: row.y, w: w + 2 * pad, h: row.tall, angle: 0, radius: 0, ink: 1, alpha: 1 };
    }
    function arrival(): var { return shapeOf(0); }
    function departure(): var { return shapeOf(Math.max(0, sung - 1)); }
    // The longest word is in the cover's colour.
    readonly property int longest: {
        let best = 0;
        for (let i = 1; i < words.length; i++) {
            if (words[i].text.length > words[best].text.length)
                best = i;
        }
        return best;
    }

    Repeater {
        model: scene.rows

        Item {
            id: row
            required property var modelData
            required property int index
            readonly property int count: modelData.last - modelData.first + 1
            readonly property real width0: {
                let sum = 0;
                for (let i = modelData.first; i <= modelData.last; i++)
                    sum += scene.ems[i] * modelData.size;
                return sum;
            }
            // How much wider all the swelling would make it.
            readonly property real swollen: {
                let sum = 0;
                for (let i = 0; i < items.count; i++)
                    sum += scene.ems[modelData.first + i] * modelData.size * (items.itemAt(i)?.swell ?? 0);
                return sum;
            }
            // A row stays as wide as it is, so a word alone in one only grows taller.
            readonly property real give: width0 / (width0 + swollen)
            readonly property bool here: scene.sung > modelData.first && scene.sung <= modelData.last + 1
            x: (scene.width - width0 - scene.gap * modelData.size * (count - 1)) / 2 + (index % 2 ? 1 : -1) * scene.leaveT * scene.leaveT * scene.width * 0.4
            y: modelData.y
            opacity: 1 - scene.leaveT

            Repeater {
                id: items
                model: scene.words.slice(row.modelData.first, row.modelData.last + 1)

                Item {
                    id: word
                    required property var modelData
                    required property int index
                    readonly property int place: row.modelData.first + index
                    readonly property bool lit: place < scene.sung
                    readonly property bool now: place === scene.sung - 1
                    property real swell: now ? Math.min(0.5, 1.1 / Math.max(1, scene?.ems[place] ?? 1)) : 0
                    Behavior on swell { enabled: Appearance.animationsEnabled; SpringAnimation { spring: 6; damping: 0.3; epsilon: 0.002 } }
                    readonly property real wide: !scene ? 0 : scene.ems[place] * row.modelData.size * (1 + swell) * row.give
                    readonly property real before: {
                        let sum = 0;
                        for (let i = 0; scene && i < index; i++)
                            sum += (items.itemAt(i)?.wide ?? 0) + scene.gap * row.modelData.size;
                        return sum;
                    }
                    width: wide
                    x: scene?.rtl ? row.width0 + scene.gap * row.modelData.size * (row.count - 1) - before - wide : before
                    FolioText {
                        id: letters
                        page: scene.page
                        face: "heavy"
                        size: row.modelData.size
                        text: scene.page.shape("heavy", word.modelData.text)
                        y: -row.modelData.top * row.modelData.size - letters.baselineOffset
                        transform: Scale {
                            origin.y: row.modelData.top * row.modelData.size + letters.baselineOffset + row.modelData.ink * row.modelData.size / 2
                            xScale: word.wide / Math.max(1, (scene?.ems[word.place] ?? 1) * row.modelData.size)
                            yScale: 1 + 0.35 * word.swell
                        }
                        tone: word.modelData.key || word.place === scene.longest ? scene.page.accentFor(scene.ink) : scene.ink
                        opacity: scene.awaiting && word.place === 0 ? 0 : word.lit ? 1 : 0.36
                        Behavior on opacity { enabled: !scene.awaiting && Appearance.animationsEnabled; NumberAnimation { duration: 80 } }
                    }
                }
            }
            transform: Scale { yScale: row.modelData.squat }
        }
    }

    FolioCatch {
        readonly property var spot: scene.shapeOf(0)
        scene: scene
        rtl: scene.rtl
        x: spot?.x ?? 0
        y: spot?.y ?? 0
        width: spot?.w ?? 0
        height: spot?.h ?? 0
        color: scene.shapeTone
    }
}
