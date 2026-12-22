pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Page turn and Headline. Lines are set onto one large sheet, each against the
// edge of the last, and the view travels across it: the sheet swings a quarter
// turn, rides up, or the view dives into a line set tiny beside the last one or
// pulls back to a huge one. The line just sung stays at the edge of the frame.
FolioScene {
    id: world

    // Headline: tilted block capitals in mixed sizes, each word landing with a
    // stacked ghost. Otherwise: bold serif with quarter turns.
    property bool headline: false
    readonly property string face: headline ? "heavy" : "serifBold"

    property var blocks: []
    readonly property var moves: headline ? ["below", "pull", "below", "dive"]
        : ["left", "below", "dive", "right", "pull", "below"]
    property int turns: Math.floor(Folio.noise(lineIndex, 8) * moves.length)
    // Where the view is: the sheet point it is centred on, how far the sheet
    // is turned, and where on the stage that point sits.
    property real viewX: 0
    property real viewY: 0
    property real viewAngle: 0
    // How far in the view is, as a logarithm so the zoom runs evenly.
    property real viewZoom: 0
    property real aimX: width / 2
    property real aimY: height / 2
    readonly property int travel: (headline ? 620 : 780) * (1 - 0.4 * quick)

    component Glide: Behavior {
        enabled: Appearance.animationsEnabled && world.blocks.length > 1
        // Runs slightly past and settles back, all parts together.
        NumberAnimation { duration: world.travel; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
    }
    Glide on viewX {}
    Glide on viewY {}
    Glide on viewAngle {}
    Glide on viewZoom {}
    Glide on aimX {}
    Glide on aimY {}

    leaveDuration: 340
    opacity: 1 - leaveT
    scale: 1 + leaveT * (headline ? 0.5 : -0.35)

    Component.onCompleted: world.add(world.lineIndex, world.words)

    function gaze(): var { return { x: aimX, y: aimY }; }

    function accepts(index: int): bool {
        return !world.leaving && world.page.sceneFor(index).section === world.page.sceneFor(world.lineIndex).section;
    }

    function add(index: int, words: var): void {
        const list = world.blocks;
        const last = list.length > 0 ? list[list.length - 1] : null;
        const W = world.width, H = world.height, fill = world.page.fill;
        // How this line joins the last one: beside it after a quarter turn,
        // below it, or below it at another size altogether.
        const kind = !last ? "first" : world.moves[world.turns++ % world.moves.length];
        const side = kind === "left" || kind === "right";
        // A slight lean keeps the straight joins from looking like a list.
        const lean = side ? 0 : (Folio.noise(world.lineIndex, 3) < 0.5 ? -1 : 1)
            * (world.headline ? 5 + 6 * Folio.noise(world.lineIndex, 5) : 6);

        const boxW = W * fill * (side ? 0.77 : 1);
        const boxH = H * fill * (kind === "below" ? 0.7 : kind === "pull" ? 0.78 : side ? 0.95 : 0.85);
        const weights = world.headline ? Folio.emphasis(words) : undefined;
        const options = { gap: 0.26, lead: world.headline ? 0.98 : 1.12, weights: weights,
                          rtl: Folio.isRtl(words),
                          maxSize: H * 0.42 * world.page.textScale };
        const ems = words.map(word => world.page.room(world.face, word));
        let layout = Folio.fit(ems, boxW, boxH, options);
        const shrink = Folio.tiltScale(layout.width, layout.height, lean, boxW, boxH);
        if (shrink < 1)
            layout = Folio.fit(ems, layout.width * shrink * 1.001, layout.height * shrink * 1.001, options);
        const w = layout.width, h = layout.height;
        const space = Math.max(8, Math.min(W, H) * 0.045);

        // The new block's place on the sheet, worked out from where the last
        // one should appear next to it once the sheet has turned.
        const size = last ? last.size * (kind === "dive" ? 0.12 : kind === "pull" ? 6 : 1) : 1;
        // How big the last line looks from this one.
        const ratio = last ? last.size / size : 1;
        let angle = 0, x = 0, y = 0, dx = 0, dy = 0;
        if (last) {
            angle = last.angle + (kind === "left" ? 90 : kind === "right" ? -90 : 0);
            if (side) {
                dx = (kind === "left" ? -1 : 1) * (w / 2 + space + last.h / 2);
            } else if (kind === "dive") {
                // Just past the end of the last line, level with its last row.
                dx = -(w / 2 + space * 1.5 + last.w * ratio / 2);
                dy = -(last.h * ratio / 2 - last.rowHeight * ratio * 0.55);
            } else {
                dx = (last.w * ratio - w) / 2;
                dy = -(h / 2 + space * 0.5 + last.h * ratio / 2);
            }
            const a = angle * Math.PI / 180;
            x = last.x - (dx * Math.cos(a) - dy * Math.sin(a)) * size;
            y = last.y - (dx * Math.sin(a) + dy * Math.cos(a)) * size;
        }

        const block = blockComponent.createObject(sheet, {
            words: words, layout: layout, x: x - w / 2, y: y - h / 2, rotation: angle, scale: size
        });
        for (let i = 0; i < list.length; i++)
            list[i].item.age = list.length - i;
        while (list.length > 2)
            list.shift().item.destroy();
        world.blocks = list.concat([{ item: block, x: x, y: y, w: w, h: h, angle: angle, size: size,
            rowHeight: words.length > 0 ? layout.words[words.length - 1].h : h }]);

        world.viewX = x;
        world.viewY = y;
        world.viewAngle = lean - angle;
        world.viewZoom = -Math.log(size);
        // Sit off centre by as much as leaves the last line in view.
        const tilt = Math.abs(lean) * Math.PI / 180;
        const roomX = Math.max(0, (W - w * Math.cos(tilt) - h * Math.sin(tilt)) / 2 - W * 0.06);
        const roomY = Math.max(0, (H - w * Math.sin(tilt) - h * Math.cos(tilt)) / 2 - H * 0.05);
        world.aimX = W / 2 + (side ? (kind === "left" ? 1 : -1) * Math.min(roomX, (space + last.h) / 2) : 0);
        world.aimY = H / 2 + (kind === "below" || kind === "pull" ? Math.min(roomY, (space + last.h * ratio) / 2) : 0);
    }

    Item {
        id: sheet
        transform: [
            Translate { x: -world.viewX; y: -world.viewY },
            Rotation { angle: world.viewAngle },
            Scale { xScale: Math.exp(world.viewZoom); yScale: xScale },
            Translate { x: world.aimX; y: world.aimY }
        ]
    }

    Component {
        id: blockComponent

        Item {
            id: block
            required property var words
            required property var layout
            // 0 for the line being sung, counting up as newer ones arrive.
            property int age: 0
            readonly property bool along: Folio.noise(words[0]?.t ?? 0, 4) < 0.4
            readonly property int count: {
                if (block.age > 0)
                    return block.words.length;
                const at = world.page.pos + 0.03;
                let n = 0;
                while (n < block.words.length && block.words[n].t <= at)
                    n++;
                return n;
            }
            width: layout.width
            height: layout.height
            opacity: age === 0 ? 1 : age === 1 ? 0.5 : 0
            Behavior on opacity { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 420 } }

            Repeater {
                model: block.words

                Item {
                    id: word
                    required property var modelData
                    required property int index
                    readonly property var spot: block.layout.words[index]
                    readonly property bool shown: index < block.count
                    // Settles from 1 to 0 as the word lands.
                    property real land: shown ? 0 : 1
                    Behavior on land {
                        enabled: Appearance.animationsEnabled
                        NumberAnimation { duration: world.headline ? 260 : 240; easing.type: Easing.OutCubic }
                    }
                    x: spot.x
                    y: spot.y
                    width: spot.w
                    height: spot.h
                    transform: FolioSway {
                        page: world.page; seed: word.index; size: word.spot.size
                        w: word.width; h: word.height; landed: word.shown
                    }

                    // The stacked ghost: copies to either side closing up, on
                    // the upright or along the line, a line at a time.
                    Repeater {
                        model: world.headline ? [-2, -1, 1, 2] : []
                        FolioText {
                            required property int modelData
                            page: world.page
                            face: world.face
                            size: word.spot.size
                            text: world.page.shape(world.face, word.modelData.text)
                            height: word.height
                            sungWord: word.modelData
                            tone: world.ink
                            x: block.along ? modelData * word.land * word.spot.size * 0.34 : 0
                            y: block.along ? 0 : modelData * word.land * word.spot.size * 0.2
                            opacity: word.shown && word.land > 0.01 ? 0.3 / Math.abs(modelData) : 0
                        }
                    }

                    FolioText {
                        page: world.page
                        face: world.face
                        size: word.spot.size
                        text: world.page.shape(world.face, word.modelData.text)
                        height: word.height
                        sungWord: word.modelData
                        tone: world.ink
                        // The word about to be sung shows faintly in its place.
                        opacity: word.shown ? 1 - word.land * 0.8
                            : world.faint(!world.headline && word.index === block.count ? 0.14 : 0)
                        Behavior on opacity { enabled: Appearance.animationsEnabled && !word.shown; NumberAnimation { duration: 160 } }
                    }
                }
            }
        }
    }
}
