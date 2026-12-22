pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Cuts: a fast line taken phrase by phrase, two to four words at a time, each
// phrase set as big as the page allows in a picture of its own and cut to on the
// beat: solid type, a panel of ink, a tape across the page, an echo running off
// either side. The words of a phrase are all there when it comes, and stay put.
FolioScene {
    id: scene
    // Long enough on the page to be read in one look.
    readonly property var phrases: {
        const out = [], n = words.length;
        let first = 0;
        for (let i = 0; i < n; i++) {
            const lasts = (i + 1 < n ? words[i + 1].t : words[i].t + words[i].d + 0.4) - words[first].t;
            const count = i - first + 1;
            const stop = /[,.!?;:)]$/.test(words[i].text);
            const letters = words.slice(first, i + 1).reduce((sum, word) => sum + Array.from(word.text).length, 0);
            if (i === n - 1 || (lasts >= 0.5 && (count >= 3 || letters >= 12 || (stop && count >= 2))) || count >= 5) {
                out.push({ first: first, last: i });
                first = i + 1;
            }
        }
        // A word left over goes with the phrase before it.
        const end = out[out.length - 1];
        if (out.length > 1 && end.first === end.last && end.last - out[out.length - 2].first < 5) {
            out.pop();
            out[out.length - 1].last = end.last;
        }
        return out;
    }
    readonly property int current: {
        // Cut a moment ahead of the first word, so the eye is there for it.
        const at = scene.page.pos + 0.1;
        let i = phrases.length - 1;
        while (i > 0 && words[phrases[i].first].t > at)
            i--;
        return i;
    }
    leaveDuration: 60
    // The panel, the tape or the word goes on to the next scene.
    property Item shown: null
    shapeTone: shown?.fill ?? ink
    function arrival(): var { return cuts.itemAt(0)?.item?.shape(0) ?? null; }
    function departure(): var {
        const cut = cuts.itemAt(current);
        return cut?.item?.shape(Math.max(cut.first, Math.min(cut.last, sung - 1))) ?? null;
    }
    function gaze(): var { return { x: width / 2, y: height / 2 }; }

    Repeater {
        id: cuts
        model: scene.phrases

        Loader {
            id: cut
            required property var modelData
            required property int index
            readonly property bool now: index === scene.current
            onNowChanged: if (now && item) scene.shown = item
            onItemChanged: if (now && item) scene.shown = item
            // 0 out, 1 in: gone at once, and the next snaps on.
            property real t: 0
            Component.onCompleted: t = Qt.binding(() => cut.now ? 1 : 0)
            Behavior on t {
                enabled: Appearance.animationsEnabled
                SequentialAnimation {
                    PauseAnimation { duration: cut.now ? 40 : 0 }
                    NumberAnimation { duration: cut.now ? 170 : 45; easing.type: cut.now ? Easing.OutExpo : Easing.Linear }
                }
            }
            readonly property int first: modelData.first
            readonly property int last: modelData.last
            readonly property int side: Folio.noise(scene.lineIndex, index + 21) < 0.5 ? -1 : 1
            // Never the same picture twice running, from line to line either.
            readonly property int kind: (Math.floor(Folio.noise(Math.floor(scene.lineIndex / 2), 22) * 5) + (scene.lineIndex % 2) * 3 + index) % 5
            anchors.fill: parent
            active: Math.abs(index - scene.current) <= 1 || t > 0
            visible: t > 0.01
            z: now ? 1 : 0
            // One picture at a time, never two through each other.
            opacity: (now ? Math.min(1, t * 2.5) : Math.max(0, t * 2 - 1)) * (1 - scene.leaveT)
            sourceComponent: [solidCut, panelCut, tapeCut, echoCut, panelCut][kind]

            // Type from edge to edge.
            Component {
                id: solidCut
                Item {
                    readonly property color fill: solid.longest === cut.first ? scene.page.accentFor(scene.ink) : scene.ink
                    function shape(place: int): var { return solid.shapeOf(place, false, -2 * cut.side); }
                    FolioRows {
                        id: solid
                        catches: cut.index === 0
                        scene: scene
                        first: cut.first; last: cut.last
                        anchors.centerIn: parent
                        width: scene.width * 0.93
                        height: scene.height * 0.84
                        rotation: -2 * cut.side
                        accents: true
                        scale: 1.16 - 0.16 * cut.t
                    }
                }
            }

            // White on a slab of ink, or of the cover's colour, that shuts like a door.
            Component {
                id: panelCut
                Item {
                    id: door
                    function shape(place: int): var {
                        const w = scene.width * 1.3, h = scene.height * 0.8;
                        return { x: (scene.width - w) / 2, y: (scene.height - h) / 2, w: w, h: h, angle: 5 * cut.side, radius: 0, ink: 1, alpha: 1 };
                    }
                    opacity: scene.awaiting ? 0 : 1
                    readonly property color fill: cut.kind === 1 ? scene.page.accentFor(scene.ink) : scene.ink
                    Item {
                        anchors.centerIn: parent
                        width: scene.width * 1.3
                        height: scene.height * 0.8
                        rotation: 5 * cut.side
                        Rectangle {
                            x: cut.side < 0 ? 0 : parent.width - width
                            width: parent.width * cut.t
                            height: parent.height
                            color: door.fill
                            antialiasing: true
                        }
                        FolioRows {
                            scene: scene
                            first: cut.first; last: cut.last
                            anchors.centerIn: parent
                            width: scene.width * 0.84
                            height: parent.height * 0.8
                            tone: scene.paper
                            keys: cut.kind !== 1
                            faint: 0.55
                            opacity: Math.max(0, cut.t * 2 - 1)
                        }
                    }
                }
            }

            // One row on a tape stuck across the page, with thinner ones behind it.
            Component {
                id: tapeCut
                Item {
                    id: tapes
                    readonly property color fill: scene.page.accentFor(scene.ink)
                    function shape(place: int): var {
                        const w = scene.width * 1.3, h = scene.height * 0.46;
                        return { x: (scene.width - w) / 2, y: (scene.height - h) / 2, w: w, h: h, angle: -6 * cut.side, radius: 0, ink: 1, alpha: 1 };
                    }
                    opacity: scene.awaiting ? 0 : 1
                    readonly property string phrase: scene.words.slice(cut.first, cut.last + 1).map(word => scene.page.shape("heavy", word.text)).join(" ")
                    readonly property real thin: scene.height * 0.105
                    // The band is there as the block lands, and the rest comes up on it.
                    property real bare: scene.awaiting ? 0 : 1
                    Behavior on bare { enabled: Appearance.animationsEnabled && !scene.awaiting; NumberAnimation { duration: 130 } }
                    Repeater {
                        model: 2
                        Item {
                            id: thin
                            required property int index
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: (index ? 1 : -1) * scene.height * 0.35
                            width: scene.width * 1.4
                            height: tapes.thin * 1.5
                            rotation: (index ? 4 : 9) * cut.side
                            clip: true
                            opacity: tapes.bare
                            Rectangle { anchors.fill: parent; color: "transparent"; border.color: scene.ink; border.width: Math.max(1, scene.height * 0.006); antialiasing: true }
                            Row {
                                x: -scene.width * 0.3 + (thin.index ? -1 : 1) * scene.width * (0.2 * cut.t + 0.035 * scene.sung)
                                Behavior on x { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                height: parent.height
                                spacing: tapes.thin * 0.7
                                Repeater {
                                    model: Math.min(14, Math.ceil(scene.width * 2.2 / Math.max(20, scene.page.em("heavy", tapes.phrase) * tapes.thin + tapes.thin * 0.7)))
                                    FolioText {
                                        page: scene.page; face: "heavy"; size: tapes.thin
                                        text: tapes.phrase; height: tapes.thin * 1.5; tone: scene.ink; opacity: 0.5
                                    }
                                }
                            }
                        }
                    }
                    Item {
                        anchors.centerIn: parent
                        width: scene.width * 1.3
                        height: scene.height * 0.46
                        rotation: -6 * cut.side
                        scale: 1.25 - 0.25 * cut.t
                        Rectangle { anchors.fill: parent; color: scene.page.accentFor(scene.ink); antialiasing: true }
                        FolioRows {
                            scene: scene
                            first: cut.first; last: cut.last
                            anchors.centerIn: parent
                            width: scene.width * 0.88
                            height: parent.height * 0.78
                            opacity: tapes.bare
                            tone: scene.paper
                            keys: false
                            faint: 0.55
                        }
                    }
                }
            }

            // The phrase again and again above and below, sliding a step a word.
            Component {
                id: echoCut
                Item {
                    id: echo
                    readonly property color fill: scene.ink
                    function shape(place: int): var { return middle.shapeOf(place, false, 0); }
                    anchors.fill: parent
                    readonly property real tall: height * 0.44
                    property real step: scene.sung
                    Behavior on step { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                    Repeater {
                        model: [-2, -1, 1, 2]
                        FolioRows {
                            required property int modelData
                            scene: scene
                            first: cut.first; last: cut.last
                            readonly property int far: Math.abs(modelData)
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: modelData * echo.tall * (far === 1 ? 0.86 : 0.74)
                            anchors.horizontalCenterOffset: (modelData % 2 ? 1 : -1) * cut.side * echo.width * (0.05 * far + 0.045 * (echo.step - cut.first))
                            width: echo.width * 0.93
                            height: echo.tall * (far === 1 ? 0.62 : 0.36)
                            opacity: 0.2 / far
                            faint: 1
                        }
                    }
                    FolioRows {
                        id: middle
                        catches: cut.index === 0
                        scene: scene
                        first: cut.first; last: cut.last
                        anchors.centerIn: parent
                        width: echo.width * 0.93
                        height: echo.tall
                        scale: 0.8 + 0.2 * cut.t
                    }
                }
            }
        }
    }
}
