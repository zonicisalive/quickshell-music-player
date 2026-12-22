pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Bricks: every word is a key with its name on it, all of them there from the
// start. Sung, a key is punched in: it fills with ink and gives, and those beside
// it are knocked aside and rock back.
FolioScene {
    id: scene
    readonly property var weights: Folio.emphasis(words)
    layout: Folio.fit(
        words.map(word => page.em("heavy", word.text) + 0.62),
        width * page.fill * 1.02, height * page.fill * 0.94,
        { gap: 0.13, lead: 1.5, center: true, rtl: Folio.isRtl(words), maxSize: height * 0.27 * page.textScale })
    leaveDuration: 300
    // The key last struck goes over to the next line's first.
    function keyAt(index: int): var {
        const spot = scene.layout.words[index];
        if (!spot)
            return null;
        const inset = spot.size * 0.08;
        const at = scene.around(spot, { h: spot.h - 2 * inset, radius: spot.size * 0.48 / (spot.h - 2 * inset) });
        at.y += inset;
        return at;
    }
    function arrival(): var { return keyAt(0); }
    function departure(): var { return keyAt(Math.max(0, sung - 1)); }

    // It is down already when the last line's key landed on it.
    property bool handed: false
    onAwaitingChanged: if (awaiting) handed = true

    // The last key struck, and how hard it still shakes the rest.
    property int struck: -1
    property real shock: 0
    onSungChanged: {
        if (sung < 1)
            return;
        struck = sung - 1;
        if (Appearance.animationsEnabled)
            blow.restart();
    }
    SpringAnimation { id: blow; target: scene; property: "shock"; from: 1; to: 0; spring: 5; damping: 0.2; epsilon: 0.004 }

    Item {
        anchors.centerIn: parent
        width: scene.layout.width
        height: scene.layout.height

        Repeater {
            model: scene.words

            Item {
                id: brick
                required property var modelData
                required property int index
                readonly property var spot: scene.layout.words[index] ?? scene.nowhere
                readonly property bool sung: index < scene.sung
                readonly property bool lit: sung || (index === 0 && scene.handed)
                readonly property color fill: modelData.key || scene.weights[index] === 1 && Folio.noise(scene.lineIndex, index + 3) < 0.6 && index > 0 ? scene.page.accentFor(scene.ink) : scene.ink
                property real t: lit ? 1 : 0
                Behavior on t { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
                // 1 as it is struck.
                property real hit: 0
                onSungChanged: if (sung && Appearance.animationsEnabled) give.restart()
                SpringAnimation { id: give; target: brick; property: "hit"; from: 1; to: 0; spring: 5.5; damping: 0.26; epsilon: 0.004 }
                // Away from the key that was struck, less the further off.
                readonly property var push: {
                    const from = scene.layout.words[scene.struck];
                    if (!from || scene.struck === index || scene.shock === 0)
                        return { x: 0, y: 0 };
                    const dx = spot.x + spot.w / 2 - from.x - from.w / 2, dy = spot.y - from.y;
                    const far = Math.hypot(dx, dy), k = scene.shock * spot.size * 0.16 * Math.exp(-far / (spot.size * 3));
                    return { x: dx / Math.max(1, far) * k, y: dy / Math.max(1, far) * k };
                }
                // They drop off one after another.
                readonly property real gone: Math.max(0, Math.min(1, scene.leaveT * 1.6 - 0.6 * index / Math.max(1, scene.words.length)))
                x: spot.x + push.x
                y: spot.y + push.y + gone * gone * scene.height * 0.25
                width: spot.w
                height: spot.h
                opacity: 1 - gone
                scale: 1 - 0.1 * hit
                rotation: (index % 2 ? 1 : -1) * hit * 2.2

                Rectangle {
                    anchors.fill: parent
                    anchors.topMargin: brick.spot.size * 0.08
                    anchors.bottomMargin: brick.spot.size * 0.08
                    radius: brick.spot.size * 0.24
                    color: Qt.alpha(brick.fill, 0.07 + 0.93 * brick.t)
                    border.width: Math.max(1, brick.spot.size * 0.03)
                    border.color: Qt.alpha(scene.ink, 0.3 * (1 - brick.t))
                    antialiasing: true
                }
                FolioText {
                    page: scene.page
                    face: "heavy"
                    size: brick.spot.size
                    text: scene.page.shape("heavy", brick.modelData.text)
                    x: (brick.width - width) / 2
                    height: brick.height
                    tone: brick.t > 0.4 ? scene.paper : scene.ink
                    opacity: brick.lit ? 1 : 0.55
                }
            }
        }
    }
}
