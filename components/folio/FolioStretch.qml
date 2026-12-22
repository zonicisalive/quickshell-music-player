pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Stretch: the line fills the page from edge to edge, and the row being sung is
// drawn out tall while the others are pressed flat to make room for it.
FolioScene {
    id: scene
    readonly property var ems: words.map(word => page.room("heavy", word))
    readonly property real boxW: width * Math.min(0.94, page.fill * 1.04)
    readonly property real boxH: height * Math.min(0.92, page.fill * 1.04)
    readonly property real gap: Math.max(4, height * 0.026)
    readonly property bool rtl: Folio.isRtl(words)
    // Each as wide as the page: { first, last, size, top, tall }, where top and
    // tall are where the ink of its letters sits.
    readonly property var rows: Folio.balance(ems, 0.26, Math.max(1, Math.min(words.length, 5, Math.round(ems.reduce((sum, em) => sum + em + 0.26, 0) / 5.4)))).map(row => {
        let span = 0.26 * (row[1] - row[0]);
        for (let i = row[0]; i <= row[1]; i++)
            span += scene.ems[i];
        const size = Math.min(scene.height * 0.7, scene.boxW / Math.max(0.4, span));
        const ink = scene.page.inkBox("heavy", scene.words.slice(row[0], row[1] + 1).map(word => word.text).join(" "));
        return { first: row[0], last: row[1], size: size, span: span * size, top: ink.top * size, tall: Math.max(1, ink.tall * size) };
    })
    readonly property int current: {
        for (let i = rows.length - 1; i > 0; i--) {
            if (scene.sung > rows[i].first)
                return i;
        }
        return 0;
    }
    leaveDuration: 380

    Item {
        id: sheet
        anchors.centerIn: parent
        width: scene.boxW
        height: scene.boxH
        // Opens out of a line and shuts back into one.
        property real open: Appearance.animationsEnabled ? 0 : 1
        SpringAnimation on open { running: Appearance.animationsEnabled; from: 0; to: 1; spring: 2.2; damping: 0.26; epsilon: 0.001 }
        readonly property real shown: Math.max(0.001, open * (1 - scene.leaveT * scene.leaveT))
        opacity: Math.min(1, open * 3) * (1 - Math.pow(scene.leaveT, 4))
        readonly property real room: boxHeight - scene.gap * (scene.rows.length - 1)
        readonly property real boxHeight: scene.boxH
        // Shares of all the rows together.
        readonly property real whole: {
            let sum = 0;
            for (let i = 0; i < bands.count; i++)
                sum += bands.itemAt(i)?.share ?? 0;
            return Math.max(0.01, sum);
        }

        Repeater {
            id: bands
            model: scene.rows

            Item {
                id: band
                required property var modelData
                required property int index
                // On the beat the tall row takes a little more.
                property real grown: index === scene.current ? 1 : 0
                Behavior on grown { enabled: Appearance.animationsEnabled; SpringAnimation { spring: 2.6; damping: 0.2; epsilon: 0.002 } }
                readonly property real share: Math.max(0.12, 0.3 + (1.5 + 0.35 * scene.page.pulse) * grown)
                readonly property real above: index === 0 ? 0 : (bands.itemAt(index - 1)?.below ?? 0) + scene.gap
                readonly property real tall: sheet.room * share / sheet.whole
                readonly property real below: above + tall
                width: sheet.width
                y: sheet.height / 2 + (above - sheet.height / 2) * sheet.shown
                height: tall * sheet.shown

                Item {
                    x: (band.width - band.modelData.span) / 2
                    transform: Scale { yScale: band.height / band.modelData.tall }

                    Repeater {
                        model: scene.words.slice(band.modelData.first, band.modelData.last + 1)
                        FolioText {
                            id: word
                            required property var modelData
                            required property int index
                            readonly property int place: band.modelData.first + index
                            readonly property real from: {
                                let x = 0;
                                for (let i = band.modelData.first; i < place; i++)
                                    x += (scene.ems[i] + 0.26) * band.modelData.size;
                                return x;
                            }
                            property real t: place < scene.sung ? 1 : 0
                            Behavior on t { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            page: scene.page
                            face: "heavy"
                            size: band.modelData.size
                            text: scene.page.shape("heavy", modelData.text)
                            x: scene.rtl ? band.modelData.span - from - scene.ems[place] * size : from
                            // Its baseline is where the tallest of its fonts puts it.
                            y: -band.modelData.top - baselineOffset
                            sungWord: modelData
                            tone: scene.ink
                            opacity: scene.faint(0.16) + (1 - scene.faint(0.16)) * t
                        }
                    }
                }
            }
        }
    }
}
