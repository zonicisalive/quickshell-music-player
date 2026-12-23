import QtQuick

// Holds one scene on the stage, so the page can move a whole scene about
// without the scene knowing.
Item {
    id: slot
    required property var page
    // Where the scene goes.
    readonly property alias body: body
    width: parent?.width ?? 0
    height: parent?.height ?? 0

    // Set lower for quiet passages.
    property real size: 1

    // What the slot does during a join; `t` runs 0..1 and at 1 an arriving
    // slot is back to rest. Amounts are for the far end of the move.
    property bool arriving: false
    property real t: arriving ? 1 : 0
    property real farX: 0
    property real farY: 0
    property real farScale: 1
    property real farAngle: 0
    property real farAlpha: 1
    property real originX: width / 2
    property real originY: height / 2
    readonly property real off: arriving ? 1 - t : t
    // Side by side with another scene, which starts right where this one ends.
    readonly property bool sliding: off > 0 && (farX !== 0 || farY !== 0)

    // Kept back until the last scene is out of the way.
    property real veil: 1
    function wait(time: int): void {
        slot.veil = 0;
        hold.duration = time;
        show.start();
    }
    SequentialAnimation {
        id: show
        PauseAnimation { id: hold }
        NumberAnimation { target: slot; property: "veil"; to: 1; duration: 140 }
    }

    // What FolioCross leaves to be seen of it.
    property real shown: 1
    opacity: shown * veil * (1 + (farAlpha - 1) * Math.min(1, off * 1.25))
    transform: [
        Scale {
            origin.x: slot.width / 2; origin.y: slot.height / 2
            xScale: slot.size; yScale: slot.size
        },
        Scale {
            origin.x: slot.originX; origin.y: slot.originY
            // Even steps of zoom, not of size.
            xScale: Math.pow(slot.farScale, slot.off); yScale: xScale
        },
        Rotation { origin.x: slot.originX; origin.y: slot.originY; angle: slot.farAngle * slot.off },
        Translate { x: slot.farX * slot.off; y: slot.farY * slot.off }
    ]

    function move(duration: int, easing: int, leaving: bool): void {
        run.duration = duration;
        run.easing.type = easing;
        slot.arriving = !leaving;
        slot.t = 0;
        run.remove = leaving;
        run.start();
    }

    NumberAnimation {
        id: run
        property bool remove: false
        target: slot; property: "t"; from: 0; to: 1
        onFinished: if (run.remove) slot.destroy()
    }

    // Where the scene is to be seen, if not everywhere, in the page's pixels: a box
    // w by h turned by `angle` about the middle of its left side, x, y. FolioCross
    // cuts a scene off at the crease with it.
    property var cut: null
    // The way there of a scene that isn't `spatial`: a matrix for the whole sheet.
    property var sheet: null

    Item {
        id: frame
        x: slot.cut ? slot.width / 2 + (slot.cut.x - slot.width / 2) / slot.size : 0
        y: slot.cut ? slot.height / 2 + (slot.cut.y - slot.height / 2) / slot.size : 0
        width: slot.width
        height: slot.height
        transformOrigin: Item.TopLeft
        rotation: slot.cut?.angle ?? 0
        Item {
            id: cutter
            y: slot.cut ? -height / 2 : 0
            width: slot.cut ? slot.cut.w : slot.width
            height: slot.cut ? slot.cut.h : slot.height
            clip: slot.cut !== null
            Item {
                // Undoes the two above.
                y: -cutter.y
                transformOrigin: Item.TopLeft
                rotation: -frame.rotation
                Item {
                    id: body
                    x: -frame.x
                    y: -frame.y
                    width: slot.width
                    height: slot.height
                    transform: Matrix4x4 {
                        matrix: {
                            const m = slot.sheet;
                            return m ? Qt.matrix4x4(m[0], m[1], 0, m[3], m[4], m[5], 0, m[7], 0, 0, 1, 0, m[12], m[13], 0, m[15]) : Qt.matrix4x4();
                        }
                    }
                }
            }
        }
    }

    // ── Motion blur ──────────────────────────────────────────────────────
    // The scene is drawn as usual and only goes through the blur while it is
    // moving fast, from how far it got since the last frame.
    readonly property var scene: body.children[0] ?? null
    readonly property bool moving: slot.page.blurring && !slot.sheet && (run.running || slot.page.punch > 0.02 || (slot.scene?.sweeps ?? false))
    onMovingChanged: {
        watch.lastOff = slot.off;
        watch.lastPunch = slot.page.punch;
        if (!slot.moving)
            smear.on = false;
    }
    FrameAnimation {
        id: watch
        running: slot.moving
        property real lastOff: 0
        property real lastPunch: 0
        onTriggered: {
            const dt = Math.max(0.004, frameTime);
            // The shutter is open for a fortieth of a second.
            const open = 0.025 / dt;
            const moved = (slot.off - lastOff) * open;
            const kicked = Math.max(0, lastPunch - slot.page.punch) * open;
            lastOff = slot.off;
            lastPunch = slot.page.punch;
            const x = slot.farX * moved + (slot.scene?.sweepX ?? 0) * 0.025;
            const y = slot.farY * moved + (slot.scene?.sweepY ?? 0) * 0.025;
            const reach = Math.max(slot.width, slot.height);
            const far = Math.min(1, reach * 0.16 / Math.max(1, Math.hypot(x, y)));
            smear.run = Qt.point(x * far, y * far);
            smear.zoom = Math.max(-0.4, Math.min(0.4, Math.log(slot.farScale) * moved)) + 0.22 * kicked;
            smear.spin = Math.max(-0.3, Math.min(0.3, slot.farAngle * Math.PI / 180 * moved));
            const amount = Math.hypot(smear.run.x, smear.run.y) / reach + Math.abs(smear.zoom) * 0.4 + Math.abs(smear.spin) * 0.6;
            smear.on = amount > (smear.on ? 0.004 : 0.009);
        }
    }
    ShaderEffect {
        id: smear
        property bool on: false
        // Room round the edges for what hangs over them.
        readonly property real spare: Math.round(Math.max(slot.width, slot.height) * 0.15)
        x: -spare
        y: -spare
        width: slot.width + 2 * spare
        height: slot.height + 2 * spare
        visible: on
        fragmentShader: "smear.qsb"
        property size size: Qt.size(width, height)
        property point middle: Qt.point(slot.originX + spare, slot.originY + spare)
        property point run
        property real zoom: 0
        property real spin: 0
        property var source: ShaderEffectSource {
            sourceItem: smear.on ? body : null
            sourceRect: Qt.rect(-smear.spare, -smear.spare, smear.width, smear.height)
            hideSource: smear.on
            visible: false
        }
    }
}
