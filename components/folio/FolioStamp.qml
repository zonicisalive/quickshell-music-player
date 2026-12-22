pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Stamp: words are struck onto the page one by one, slightly askew, the strong
// ones in boxes, and the whole page jumps under each blow.
FolioScene {
    id: scene
    readonly property var weights: Folio.emphasis(words)
    layout: Folio.fit(
        words.map(word => page.room("heavy", word) + 0.22),
        width * page.fill * 0.94, height * page.fill * 0.88,
        { gap: 0.24, lead: 1.24, weights: weights, center: true, rtl: Folio.isRtl(words), maxSize: height * 0.36 * page.textScale })
    leaveDuration: 260

    // From the last word's box to the first word's.
    function box(index: int): var {
        const spot = scene.layout.words[index];
        if (!spot)
            return null;
        const inset = spot.size * 0.08;
        const solid = scene.weights[index] === 1 && Folio.noise(scene.lineIndex, index + 3) < 0.45;
        const at = scene.around(spot, { angle: (Folio.noise(scene.lineIndex * 7 + index, 5) - 0.5) * 7,
                                        ink: solid ? 1 : 0.08 });
        return Object.assign(at, { x: at.x + inset, y: at.y + inset, w: at.w - 2 * inset, h: at.h - 2 * inset });
    }
    function arrival(): var { return scene.box(0); }
    function departure(): var {
        // The last box that was drawn, or the last word.
        for (let i = scene.sung - 1; i >= 0; i--) {
            if (scene.weights[i] === 1 && Folio.noise(scene.lineIndex, i + 3) < 0.75)
                return scene.box(i);
        }
        return scene.box(Math.max(0, scene.sung - 1));
    }

    property real kick: 0
    property real aim: 0
    onSungChanged: {
        if (sung === 0 || !Appearance.animationsEnabled)
            return;
        aim = Folio.noise(lineIndex, sung) * Math.PI * 2;
        blow.restart();
    }
    SequentialAnimation {
        id: blow
        // Waits for the word to land before the page jumps.
        PauseAnimation { duration: 110 }
        NumberAnimation { target: scene; property: "kick"; to: 1; duration: 30 }
        NumberAnimation { target: scene; property: "kick"; to: 0; duration: 260; easing.type: Easing.OutElastic }
    }

    Item {
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: Math.cos(scene.aim) * scene.kick * (1 - 0.7 * scene.quick) * scene.height * 0.022
        anchors.verticalCenterOffset: Math.sin(scene.aim) * scene.kick * (1 - 0.7 * scene.quick) * scene.height * 0.022
        width: scene.layout.width
        height: scene.layout.height

        FolioAhead { host: scene; inset: 0.11 }
        Repeater {
            model: scene.words

            Item {
                id: word
                required property var modelData
                required property int index
                readonly property var spot: scene.layout.words[index] ?? scene.nowhere
                readonly property bool strong: scene.weights[index] === 1
                // Boxes alternate between solid and outlined.
                readonly property bool solid: strong && Folio.noise(scene.lineIndex, index + 3) < 0.45
                readonly property bool boxed: strong && Folio.noise(scene.lineIndex, index + 3) < 0.75
                property real t: index < scene.sung ? 1 : 0
                Behavior on t { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 130; easing.type: Easing.InQuad } }
                x: spot.x
                y: spot.y
                width: spot.w
                height: spot.h
                transform: FolioSway {
                    page: scene.page; seed: word.index; size: word.spot.size
                    w: word.width; h: word.height; landed: true; drift: 0.7
                }
                rotation: (Folio.noise(scene.lineIndex * 7 + index, 5) - 0.5) * 7
                // Struck down from above the page, and lifted off it at the end.
                scale: 1 + (1 - t) * (1.3 - 1 * scene.quick) + scene.leaveT * 0.5
                opacity: Math.min(1, t * 1.5) * (1 - scene.leaveT)

                Rectangle {
                    visible: word.boxed
                    anchors.fill: parent
                    anchors.margins: word.spot.size * 0.08
                    color: word.solid ? scene.ink : "transparent"
                    border.color: scene.ink
                    border.width: Math.max(2, word.spot.size * 0.05)
                    antialiasing: true
                }
                FolioText {
                    page: scene.page
                    face: "heavy"
                    size: word.spot.size
                    text: scene.page.shape("heavy", word.modelData.text)
                    x: word.spot.size * 0.11
                    height: word.height
                    sungWord: word.modelData
                    tone: word.solid ? scene.paper : scene.ink
                }
                // The blow spreads out from the edge.
                Rectangle {
                    property real spread: word.t === 1 ? 1 : 0
                    Behavior on spread { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                    visible: spread > 0 && spread < 1
                    anchors.fill: parent
                    anchors.margins: -word.spot.size * 0.5 * spread
                    color: "transparent"
                    border.color: scene.ink
                    border.width: 1
                    antialiasing: true
                    opacity: 0.7 * (1 - spread)
                }
            }
        }
    }
}
