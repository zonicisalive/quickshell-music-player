pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "../../common"
import "folio.js" as Folio

// Blade, Ring and Label: a quiet serif line in the middle of the page, each
// word brought in by a simple solid shape.
FolioScene {
    id: scene

    // "blade" a thin sliver sweeps across and uncovers the word
    // "ring"  the word opens out of a disc, or a turning square, that thins
    //         to an outline
    // "label" the line is printed on a strip, which closes to a rule
    property string device: "blade"
    readonly property bool label: device === "label"
    readonly property real lead: label ? 1.42 : 1.22

    layout: Folio.fit(
        words.map(word => page.room("serif", word)),
        width * page.fill * (label ? 0.92 : 0.96), height * page.fill * 0.82,
        { gap: 0.27, lead: lead, center: !label, rtl: rtl, maxSize: height * 0.34 * page.textScale })
    readonly property bool rtl: Folio.isRtl(words)
    readonly property int rows: layout.words.length > 0 ? layout.words[layout.words.length - 1].row + 1 : 0

    leaveDuration: label ? 460 : 300

    function ringAt(index: int): var {
        const spot = layout.words[index];
        if (!spot)
            return null;
        const full = Math.max(spot.w, spot.size) * 1.22;
        const square = Folio.noise(lineIndex, index + 11) < 0.4;
        return around(spot, { x: (width - layout.width) / 2 + spot.x + (spot.w - full) / 2,
                              y: (height - layout.height) / 2 + spot.y + (spot.h - full) / 2,
                              w: full, h: full, radius: square ? 0 : 1, ink: 0.03 });
    }
    // A label's strip over words `first` to `last`, both on one row.
    function stripAt(first: int, last: int): var {
        const a = layout.words[first], b = layout.words[last];
        if (!a || !b)
            return null;
        const pad = layout.size * 0.22, h = layout.size * lead * 0.94;
        const left = Math.min(a.x, b.x);
        return around(a, { x: (width - layout.width) / 2 + left - pad,
                           y: (height - layout.height) / 2 + a.y + (layout.size * lead - h) / 2,
                           w: Math.max(a.x + a.w, b.x + b.w) - left + 2 * pad, h: h });
    }
    function arrival(): var {
        return label ? stripAt(0, 0) : device === "ring" ? ringAt(0) : null;
    }
    function departure(): var {
        const last = Math.max(0, sung - 1);
        if (!label)
            return device === "ring" ? ringAt(last) : null;
        return stripAt(layout.words.findIndex(spot => spot.row === layout.words[last]?.row), last);
    }

    Item {
        id: block
        anchors.centerIn: parent
        width: scene.layout.width
        height: scene.layout.height

        // Blade leaves the way it came: wiped off from the left.
        Item {
            id: wipe
            readonly property real over: scene.layout.size
            x: scene.device === "blade" ? -over + (block.width + 2 * over) * scene.leaveT : -over
            y: -over
            width: block.width + 2 * over - (x + over)
            height: block.height + 2 * over
            clip: scene.device === "blade" && scene.leaving
            opacity: scene.device === "ring" ? 1 - scene.leaveT : 1

            Item {
                x: -wipe.x
                y: -wipe.y

                FolioAhead { host: scene; face: "serif" }

                // Strips, one a row, each as wide as what has been sung on it.
                Repeater {
                    model: scene.label ? scene.rows : 0

                    Item {
                        id: strip
                        required property int index
                        readonly property var own: scene.layout.words.filter(spot => spot.row === strip.index)
                        readonly property int first: scene.layout.words.indexOf(own[0])
                        readonly property int done: Math.max(0, Math.min(own.length, scene.sung - first))
                        readonly property real pad: scene.layout.size * 0.22
                        // The strip closes in the first half of the exit; the
                        // dot runs off along the rule in the second.
                        readonly property real close: Math.min(1, scene.leaveT * 2)
                        readonly property real run: Math.max(0, scene.leaveT * 2 - 1)
                        readonly property real full: scene.layout.size * scene.lead * 0.94
                        // From the edge the row starts at to the last word sung.
                        readonly property var end: own[Math.max(0, done - 1)]
                        x: (scene.rtl ? end.x : own[0].x) - pad
                        y: own[0].y + (scene.layout.size * scene.lead - height) / 2
                        width: done > 0 ? (scene.rtl ? own[0].x + own[0].w - end.x : end.x + end.w - own[0].x) + 2 * pad : 0
                        height: Math.max(2, full * (1 - close))
                        transform: FolioSway {
                            page: scene.page; seed: strip.index; size: scene.layout.size
                            w: strip.width; h: strip.height; landed: strip.done > 0; rise: 0.7; drift: 0.7
                        }
                        Behavior on x {
                            enabled: Appearance.animationsEnabled && scene.rtl
                            NumberAnimation { duration: 260; easing.type: Easing.OutQuint }
                        }
                        Behavior on width {
                            enabled: Appearance.animationsEnabled
                            NumberAnimation { duration: 260; easing.type: Easing.OutQuint }
                        }

                        Rectangle {
                            x: strip.width * strip.run
                            width: strip.width - x
                            height: strip.height
                            // The words show on the carried strip meanwhile.
                            color: scene.awaiting ? "transparent" : scene.ink
                            clip: true

                            Repeater {
                                model: strip.own
                                FolioText {
                                    required property var modelData
                                    required property int index
                                    page: scene.page
                                    size: modelData.size
                                    text: scene.words[strip.first + index].text
                                    x: modelData.x - strip.x
                                    height: strip.full
                                    y: (strip.height - strip.full) / 2
                                    sungWord: scene.words[strip.first + index]
                                    tone: scene.paper
                                }
                            }
                        }
                        Rectangle {
                            visible: strip.close >= 1 && strip.done > 0
                            width: Math.max(6, scene.layout.size * 0.16)
                            height: width
                            radius: width / 2
                            x: strip.width * strip.run - width / 2
                            y: (strip.height - height) / 2
                            color: scene.ink
                            opacity: 1 - strip.run * strip.run
                        }
                    }
                }

                Repeater {
                    model: scene.label ? [] : scene.words

                    Item {
                        id: word
                        required property var modelData
                        required property int index
                        readonly property var spot: scene.layout.words[index] ?? ({ x: 0, y: 0, w: 0, h: 0, size: 1 })
                        readonly property bool shown: index < scene.sung
                        property real t: shown ? 1 : 0
                        Behavior on t {
                            enabled: Appearance.animationsEnabled
                            NumberAnimation {
                                duration: scene.device === "ring" ? 560
                                    : Math.max(220, Math.min(480, word.modelData.d * 1000))
                                easing.type: scene.device === "ring" ? Easing.OutQuart : Easing.InOutQuad
                            }
                        }
                        x: spot.x
                        y: spot.y
                        width: spot.w
                        height: spot.h
                        transform: FolioSway {
                            page: scene.page; seed: word.index; size: word.spot.size
                            w: word.width; h: word.height; landed: word.shown
                        }

                        Item {
                            // The blade uncovers the word from the left; room at
                            // the sides keeps overhanging letters whole.
                            readonly property real room: word.spot.size * 0.15
                            x: -room
                            width: scene.device === "blade" ? (word.width + 2 * room) * word.t : word.width + 2 * room
                            height: word.height
                            clip: scene.device === "blade" && word.t < 1

                            FolioText {
                                page: scene.page
                                size: word.spot.size
                                text: word.modelData.text
                                x: parent.room
                                height: word.height
                                sungWord: word.modelData
                                tone: scene.ink
                                opacity: scene.device === "ring" ? Math.max(0, Math.min(1, (word.t - 0.3) * 2.5)) : 1
                            }
                        }

                        // The blade: a long sliver, pointed at both ends, that
                        // swells as it crosses the word and thins away again.
                        Shape {
                            id: blade
                            readonly property real swell: Math.sin(Math.PI * word.t)
                            readonly property real reach: word.spot.size * (0.5 + 0.75 * swell)
                            readonly property real half: word.spot.size * 0.055 * swell
                            visible: scene.device === "blade" && word.t > 0 && word.t < 1
                            preferredRendererType: Shape.CurveRenderer
                            x: word.width * word.t
                            y: word.height / 2
                            rotation: 14
                            transformOrigin: Item.TopLeft

                            ShapePath {
                                strokeColor: "transparent"
                                fillColor: scene.ink
                                startX: 0; startY: -blade.reach
                                PathQuad { x: 0; y: blade.reach; controlX: blade.half * 2; controlY: 0 }
                                PathQuad { x: 0; y: -blade.reach; controlX: -blade.half * 2; controlY: 0 }
                            }
                        }

                        Rectangle {
                            readonly property real full: Math.max(word.width, word.spot.size) * 1.22
                            readonly property bool square: Folio.noise(scene.lineIndex, word.index + 11) < 0.4
                            visible: scene.device === "ring" && word.t > 0 && word.t < 1 && !(scene.awaiting && word.index === 0)
                            anchors.centerIn: parent
                            width: full * (0.25 + 0.75 * word.t)
                            height: width
                            radius: square ? 0 : width / 2
                            rotation: square ? 135 * (1 - word.t) : 0
                            color: "transparent"
                            antialiasing: true
                            border.color: scene.ink
                            border.width: Math.max(1, width / 2 * Math.pow(1 - word.t, 1.6))
                            opacity: Math.min(1, (1 - word.t) * 6)
                        }
                    }
                }
            }
        }
    }

    FolioStreaks {
        anchors.fill: parent
        visible: scene.device === "blade"
        seed: scene.lineIndex
        color: scene.ink
        opacity: 0.7 * (1 - scene.leaveT)
    }
}
