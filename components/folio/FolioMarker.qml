pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Marker: the whole line in big type, and a pill of ink that darts along it from
// word to word. Its front runs ahead of its back, so it stretches as it goes and
// snaps shut on the word, which shows through it in the page's colour.
FolioScene {
    id: scene
    readonly property bool rtl: Folio.isRtl(words)
    layout: Folio.fit(
        words.map(word => page.em("heavy", word.text)),
        width * page.fill * 0.94, height * page.fill * 0.9,
        { gap: 0.34, lead: 1.24, center: true, rtl: rtl, maxSize: height * 0.36 * page.textScale })
    readonly property int current: Math.max(0, Math.min(words.length, sung) - 1)
    readonly property int row: layout.words[current]?.row ?? 0
    leaveDuration: 240
    shapeTone: page.accentFor(ink)

    // The pill goes from line to line as well.
    function pillOn(index: int): var {
        const spot = scene.layout.words[index];
        if (!spot)
            return null;
        const pad = spot.size * 0.17, h = spot.h * 0.94;
        const at = scene.around(spot, { h: h, radius: Math.min(1, spot.size * 0.6 / h) });
        return Object.assign(at, { x: at.x - pad, w: at.w + 2 * pad, y: at.y + (spot.h - h) / 2 });
    }
    function arrival(): var { return pillOn(0); }
    function departure(): var { return pillOn(current); }

    component Edge: NumberAnimation { easing.type: Easing.OutCubic }

    Item {
        id: block
        anchors.centerIn: parent
        width: scene.layout.width
        height: scene.layout.height
        opacity: 1 - scene.leaveT

        Repeater {
            model: scene.words

            FolioText {
                id: word
                required property var modelData
                required property int index
                readonly property var spot: scene.layout.words[index] ?? scene.nowhere
                page: scene.page
                face: "heavy"
                size: spot.size
                text: scene.page.shape("heavy", modelData.text)
                x: spot.x
                y: spot.y
                height: spot.h
                tone: scene.ink
                opacity: index < scene.sung ? 1 : 0.36
            }
        }

        // Every row has a pill of its own; it opens on the row's first word and
        // shuts when the singing moves on.
        Repeater {
            model: (scene.layout.words[scene.layout.words.length - 1]?.row ?? -1) + 1

            Item {
                id: pill
                required property int index
                // On the first word before it is sung, so the eye is there in time.
                readonly property bool on: index === scene.row
                readonly property var own: scene.layout.words.filter(spot => spot.row === pill.index)
                readonly property int first: scene.layout.words.indexOf(own[0])
                // On another row it waits at the word it left, or at the first.
                property int held: 0
                readonly property int place: scene.current - first
                onPlaceChanged: if (on) held = Math.max(0, Math.min(own.length - 1, place))
                onOnChanged: if (on) held = Math.max(0, Math.min(own.length - 1, place))
                Component.onCompleted: if (on) held = Math.max(0, Math.min(own.length - 1, place))
                readonly property var spot: own[held] ?? scene.nowhere
                readonly property real pad: spot.size * 0.17
                property real from: spot.x - pad
                property real to: spot.x + spot.w + pad
                // Opens from the start of a word, and slides off at its end.
                property real open: on ? 1 : 0
                Behavior on from { enabled: Appearance.animationsEnabled && pill.open > 0.3; Edge { duration: scene.rtl ? 70 : 190 } }
                Behavior on to { enabled: Appearance.animationsEnabled && pill.open > 0.3; Edge { duration: scene.rtl ? 190 : 70 } }
                Behavior on open { enabled: Appearance.animationsEnabled; Edge { duration: 130 } }
                // Drawn out, it is thinner.
                readonly property real drawn: Math.max(0, (to - from) / Math.max(1, spot.w + 2 * pad) - 1)
                readonly property real full: spot.h * 0.94 * (1 - 0.22 * Math.min(1, drawn)) * (1 + 0.05 * scene.page.pulse)
                readonly property real wide: Math.max(1, to - from)
                x: from + (on === scene.rtl ? wide * (1 - open) : 0)
                y: spot.y + (spot.h - height) / 2
                width: wide * open
                height: Math.max(1, full)
                visible: open > 0.02 && !scene.awaiting

                Rectangle {
                    anchors.fill: parent
                    radius: Math.min(height / 2, pill.spot.size * 0.3)
                    color: scene.shapeTone
                    antialiasing: true
                }
                // The same words again, in the page's colour, only inside it.
                Item {
                    anchors.fill: parent
                    clip: true
                    Repeater {
                        model: pill.own
                        FolioText {
                            required property var modelData
                            required property int index
                            page: scene.page
                            face: "heavy"
                            size: modelData.size
                            text: scene.page.shape("heavy", scene.words[pill.first + index]?.text ?? "")
                            x: modelData.x - pill.x
                            y: modelData.y - pill.y
                            height: modelData.h
                            tone: scene.paper
                        }
                    }
                }
            }
        }
    }
}
