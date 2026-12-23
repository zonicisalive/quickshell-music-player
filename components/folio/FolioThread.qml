pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Thread: the words still to come float about the page as specks of all sizes,
// strung together in a loose web. Each flies into the line as it is sung.
// Where the line sits, and how the specks lie, differs with every line.
FolioScene {
    id: scene
    layout: Folio.fit(
        words.map(word => page.room("heavy", word)),
        width * page.fill * 0.8, height * page.fill * 0.6,
        { gap: 0.34, rtl: Folio.isRtl(words), lead: 1.24, maxSize: height * 0.24 * page.textScale })
    // The line's corner of the page.
    readonly property real lineX: width * 0.05 + (width * 0.9 - layout.width) * Folio.noise(lineIndex, 21)
    readonly property real lineY: height * 0.08 + (height * 0.84 - layout.height) * Folio.noise(lineIndex, 22)
    // Specks are small whatever the line is set at.
    readonly property real speck: Math.max(7, Math.min(width, height) * 0.03)
    readonly property var keep: Qt.rect(lineX - speck, lineY - speck, layout.width + 2 * speck, layout.height + 2 * speck)
    readonly property var speckWidths: words.map(word => page.em("heavy", word.text) * speck)
    readonly property var waiting: Folio.scatter(words.length, width, height, keep, lineIndex * 31 + 1, speckWidths)
    readonly property var leavingTo: Folio.scatter(words.length, width, height, Qt.rect(width / 2, height / 2, 0, 0), lineIndex * 31 + 9, speckWidths)
    leaveDuration: 400
    function gaze(): var {
        const spot = layout.words[Math.max(0, sung - 1)] ?? nowhere;
        return { x: lineX + spot.x + spot.w / 2, y: lineY + spot.y + spot.h / 2 };
    }

    // Slow time for the specks to drift on.
    property real drift: 0
    Connections {
        target: scene.page
        enabled: scene.sung < scene.words.length
        function onDriftChanged() { scene.drift = scene.page.drift; }
    }

    // The web: each word to the next, and here and there one further on.
    readonly property var links: {
        const out = [];
        for (let i = 0; i + 1 < words.length; i++) {
            out.push({ from: i, to: i + 1, main: true });
            if (i + 3 < words.length && Folio.noise(lineIndex + 5, i) < 0.6)
                out.push({ from: i, to: i + 2 + Math.floor(Folio.noise(lineIndex, i + 40) * Math.min(3, words.length - i - 2)), main: false });
        }
        return out;
    }

    Repeater {
        model: scene.links

        // Drawn by hand: with Shapes every one of them would be cut into
        // triangles anew on every frame.
        ShaderEffect {
            id: thread
            required property var modelData
            readonly property Item from: wordItems.count > modelData.from ? wordItems.itemAt(modelData.from) : null
            readonly property Item to: wordItems.count > modelData.to ? wordItems.itemAt(modelData.to) : null
            // A side link lets go when its first word does; the main thread
            // holds until the word it leads to is sung.
            readonly property bool taut: !scene.leaving
                && (modelData.main ? modelData.to >= scene.sung : modelData.from >= scene.sung)
            readonly property real dx: (to?.midX ?? 0) - (from?.midX ?? 0)
            readonly property real dy: (to?.midY ?? 0) - (from?.midY ?? 0)
            x: from?.midX ?? 0
            y: (from?.midY ?? 0) - height / 2
            width: Math.hypot(dx, dy)
            height: 4
            transformOrigin: Item.Left
            rotation: Math.atan2(dy, dx) * 180 / Math.PI
            visible: opacity > 0
            opacity: taut ? (modelData.main ? 0.55 : 0.28) : 0
            Behavior on opacity { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 260 } }
            fragmentShader: "dash.qsb"
            property size size: Qt.size(width, height)
            property color ink: scene.ink
            property real whole: modelData.main ? 0 : 1
        }
    }

    Repeater {
        id: wordItems
        model: scene.words

        Item {
            id: word
            required property var modelData
            required property int index
            readonly property var spot: scene.layout.words[index] ?? scene.nowhere
            readonly property var wait: scene.waiting[index]
            readonly property var away: scene.leavingTo[index]
            property real t: index < scene.sung ? 1 : 0
            Behavior on t { enabled: Appearance.animationsEnabled; SpringAnimation { spring: 2; damping: 0.27; epsilon: 0.002 } }

            readonly property real sway: scene.speck * 0.9 * (1 - t)
            readonly property real waitX: wait.x + Math.sin(scene.drift * (0.7 + 0.5 * Folio.noise(index, 1)) + index * 2) * sway
            readonly property real waitY: wait.y + Math.cos(scene.drift * (0.6 + 0.5 * Folio.noise(index, 2)) + index) * sway
            readonly property real homeX: scene.lineX + spot.x + spot.w / 2
            readonly property real homeY: scene.lineY + spot.y + spot.h / 2
            readonly property real midX: (waitX + (homeX - waitX) * t) * (1 - scene.leaveT) + away.x * scene.leaveT
            readonly property real midY: (waitY + (homeY - waitY) * t) * (1 - scene.leaveT) + away.y * scene.leaveT
            readonly property real waitScale: Math.min(1, scene.speck * wait.scale / spot.size)
            width: spot.w
            height: spot.h
            transform: FolioSway {
                page: scene.page; seed: word.index; size: word.spot.size
                w: word.width; h: word.height; landed: true; drift: word.t
            }
            x: midX - width / 2
            y: midY - height / 2
            scale: (waitScale + (1 - waitScale) * t) * (1 - scene.leaveT * 0.8)
            rotation: wait.tilt * (1 - t) + away.tilt * scene.leaveT
            // Gone before the words cross on their way out.
            opacity: Math.max(0, 1 - scene.leaveT * 1.9)

            FolioText {
                page: scene.page
                face: "heavy"
                size: word.spot.size
                text: scene.page.shape("heavy", word.modelData.text)
                height: word.height
                sungWord: word.modelData
                tone: scene.ink
                opacity: 0.6 + 0.4 * word.t
            }
        }
    }
}
