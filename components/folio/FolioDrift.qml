pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Drift: a leaning line whose words arrive spaced wide and faint, then draw
// together, while hairlines pass behind.
FolioScene {
    id: scene
    readonly property real lean: (Folio.noise(lineIndex, 2) < 0.5 ? -1 : 1) * (4 + 4 * Folio.noise(lineIndex, 4))
    layout: {
        const ems = words.map(word => page.room("plain", word));
        const boxW = width * page.fill * 0.94, boxH = height * page.fill * 0.74;
        const options = { gap: 0.3, rtl: Folio.isRtl(words), lead: 1.2, maxSize: height * 0.26 * page.textScale };
        const first = Folio.fit(ems, boxW, boxH, options);
        const k = Folio.tiltScale(first.width, first.height, lean, boxW, boxH);
        return k < 1 ? Folio.fit(ems, first.width * k * 1.001, first.height * k * 1.001, options) : first;
    }
    leaveDuration: 420

    FolioStreaks {
        anchors.fill: parent
        count: 6
        seed: scene.lineIndex
        color: scene.ink
        opacity: 0.6 * (1 - scene.leaveT)
    }

    Item {
        anchors.centerIn: parent
        width: scene.layout.width
        height: scene.layout.height
        rotation: scene.lean

        FolioAhead { host: scene; face: "plain" }
        Repeater {
            model: scene.words

            FolioText {
                id: word
                required property var modelData
                required property int index
                readonly property var spot: scene.layout.words[index] ?? ({ x: 0, y: 0, w: 0, h: 0, size: 1 })
                // Joined and stacked scripts fall apart when spaced out.
                readonly property bool spaces: !/[\u0590-\u109f\u1780-\u17ff]/.test(modelData.text)
                property real t: index < scene.sung ? 1 : 0
                Behavior on t { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 620 - 400 * (scene?.quick ?? 0); easing.type: Easing.OutCubic } }
                // Words let go one after another at the end.
                readonly property real gone: Math.max(0, Math.min(1, scene.leaveT * 2 - index / Math.max(1, scene.words.length)))
                readonly property real loose: 1 - t + gone
                page: scene.page
                face: "plain"
                size: spot.size
                text: modelData.text
                font.letterSpacing: spaces ? loose * spot.size * 0.42 * (1 - 0.8 * (scene?.quick ?? 0)) : 0
                x: spot.x + (1 - t) * spot.size * 0.5 * (1 - 0.8 * scene.quick)
                y: spot.y
                height: spot.h
                transform: [word.acting, sway]
                FolioSway {
                    id: sway
                    page: scene.page; seed: word.index; size: word.spot.size
                    w: word.width; h: word.height; landed: word.index < scene.sung
                }
                sungWord: modelData
                tone: scene.ink
                opacity: t * (1 - gone)
            }
        }
    }
}
