pragma ComponentBehavior: Bound

import QtQuick

// A word in one of Folio's faces. Curve rendering keeps the outlines clean at
// full-screen sizes and while the page is turning.
Text {
    id: text
    required property var page
    property string face: "serif"
    property real size: 20
    // The word this is, as wordsFor() gives it, so it can act out how it is
    // sung and take the accent colour if the line turns on it.
    property var sungWord: null
    property color tone: "black"
    // Where a word stretches from: 0 its left end, 0.5 its middle.
    property real spread: 0
    // To put before any other transform a scene gives it.
    readonly property alias acting: acting

    font.family: page.family(face)
    font.weight: page.weight(face)
    font.variableAxes: page.axes(face)
    font.pixelSize: Math.max(1, size)
    renderType: Text.CurveRendering
    verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText
    readonly property color paint: text.sungWord?.key ? text.page.accentFor(text.tone) : text.tone
    // A whispered word stays a little lighter than the rest.
    color: actor && (actor.soft > 0 || actor.move) ? Qt.alpha(text.paint, text.paint.a * (0.15 + 0.85 * (actor.soft > 0 ? actor.veil : 1)) * (1 - 0.25 * actor.soft) * (actor.move?.[5] ?? 1)) : text.paint

    // Made as the word is reached; before that there is nothing to act.
    property var actor: null
    readonly property bool reached: text.sungWord !== null && (text.page?.pos ?? 0) + 0.03 >= text.sungWord.t
    onReachedChanged: text.cast()
    Component.onCompleted: text.cast()
    function cast(): void {
        if (text.reached && !text.actor)
            text.actor = actorComponent.createObject(text, { page: text.page, sungWord: text.sungWord });
    }
    onSungWordChanged: if (text.actor) text.actor.sungWord = text.sungWord
    Component { id: actorComponent; FolioActor {} }
    // What flies about a word that shows what it means.
    Loader {
        anchors.fill: parent
        z: -1
        active: text.actor?.bits ?? false
        sourceComponent: FolioFeel { actor: text.actor; kind: text.sungWord.feel; size: text.size; tone: text.paint; seed: text.text.length * 7 }
    }

    transform: acting
    Matrix4x4 {
        id: acting
        matrix: {
            const actor = text.actor;
            if (!actor)
                return Qt.matrix4x4();
            const wide = actor.wide, hit = actor.hit * actor.force, snap = actor.snap * (text.sungWord?.hold ?? 0);
            const move = actor.move, much = move ? actor.vigour : 0;
            if (!move && wide === 1 && hit === 0 && snap === 0 && actor.shake === 0 && actor.veil === 1 && actor.waver === 0)
                return Qt.matrix4x4();
            const calm = 1 - 0.07 * actor.soft * (1 - actor.veil);
            // A shout grows sideways only into the gaps beside it.
            const grow = Math.min(0.32 * hit, 0.16 * text.size / Math.max(1, text.width));
            const broad = move ? 1 + Math.min(move[2] * much, 0.16 * text.size / Math.max(1, text.width)) : 1;
            const sx = wide * calm * (1 + grow) * (1 + 0.05 * snap) * broad;
            const sy = calm * (1 + Math.min(0.32 * hit, grow + 0.12)) * (1 - 0.13 * snap + actor.waver) * (move ? 1 + move[3] * much : 1);
            // A long word turns less, or its ends would be among the other lines.
            const roll = actor.tremble * 0.05 + (move ? move[4] * much * Math.PI / 180 * Math.min(1, 2.6 * text.size / Math.max(1, text.width)) : 0);
            const w = text.width, h = text.height;
            // It stretches from one point, and jumps about its middle.
            const ox = text.spread * w, cx = ox + (w / 2 - ox) * wide, cy = h / 2;
            const c = Math.cos(roll), s = Math.sin(roll);
            const x = actor.tremble * text.size * 0.05 + (move ? move[0] * much * text.size : 0);
            const y = actor.soft * (1 - actor.veil) * text.size * 0.14 + (move ? move[1] * much * text.size : 0);
            return Qt.matrix4x4(c * sx, -s * sy, 0, cx - c * sx * w / 2 + s * sy * cy + x,
                                s * sx, c * sy, 0, cy - s * sx * w / 2 - c * sy * cy + y,
                                0, 0, 1, 0,
                                0, 0, 0, 1);
        }
    }
}
