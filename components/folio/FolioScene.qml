import QtQuick
import "../../common"

// One scene on Folio's page, holding one lyric line (FolioWorld holds several).
// It is created when its line starts, told to leave() when the line is over,
// and removes itself once it has gone.
Item {
    id: scene
    anchors.fill: parent

    // 0 for a line sung at an ordinary pace, 1 for one too fast to be read word by
    // word as it comes. The coming words show then; faint() gives how much, from
    // what the scene usually shows of them.
    readonly property real quick: scene.page.quickAt(scene.lineIndex)
    function faint(usual: real): real { return usual + (0.4 - usual) * scene.quick; }

    // Set by scenes that lay their words out as one block.
    property var layout: null

    // FolioLyrics: measuring, faces, colours and playback time.
    required property var page
    required property int lineIndex
    // Fixed when the scene is made, so a track change can't rewrite a line
    // that is on its way out.
    required property var words
    required property bool dark

    readonly property color ink: page.inkFor(dark)
    readonly property color paper: page.paperFor(dark)

    // Stands in for a word's spot while a layout is being worked out.
    readonly property var nowhere: ({ x: 0, y: 0, w: 1, h: 1, size: 1, row: 0 })

    // The one plain shape a scene is built round, if it has one, as
    // { x, y, w, h, angle, radius, ink, alpha }: where it is at the scene's first
    // word, and where it is when the scene goes. The page carries the last
    // scene's shape into the next one's, and until it lands the new scene is
    // `awaiting` it and leaves its own undrawn. See FolioCarrier for the units.
    function arrival(): var { return null; }
    function departure(): var { return null; }
    property bool awaiting: false
    // What that shape is filled with.
    property color shapeTone: ink
    // The middle of the word being sung, for a view that dives into it.
    function gaze(): var {
        const spot = scene.layout?.words?.[Math.max(0, scene.sung - 1)];
        return spot && scene.layout.width > 0
            ? { x: (scene.width - scene.layout.width) / 2 + spot.x + spot.w / 2,
                y: (scene.height - scene.layout.height) / 2 + spot.y + spot.h / 2 }
            : { x: scene.width / 2, y: scene.height / 2 };
    }
    // A box round one word of a block set in the middle of the scene.
    function around(spot: var, extra: var): var {
        return Object.assign({
            x: (scene.width - scene.layout.width) / 2 + spot.x,
            y: (scene.height - scene.layout.height) / 2 + spot.y,
            w: spot.w, h: spot.h, angle: 0, radius: 0, ink: 1, alpha: 1
        }, extra);
    }

    // For motion blur: whether the scene has a camera of its own that can move
    // fast, and how fast what it looks at is crossing the view, in pixels a second.
    property bool sweeps: false
    property real sweepX: 0
    property real sweepY: 0

    // The FolioSlot this scene sits in; it goes when the scene does.
    property var slot: null
    function remove(): void {
        if (scene.slot)
            scene.slot.destroy();
        else
            scene.destroy();
    }

    // While FolioCross takes the page from one 3D scene to the next: where this one
    // is, for its FolioSpace, and how far it has gone, if it is the old one.
    property var travel: null
    // Whether it goes there itself; the others are carried as they are, as a sheet.
    property bool spatial: false
    // Show it where it is now.
    function settle(): void {}
    property real parting: 0

    property bool leaving: false
    // 0..1 through the exit.
    property real leaveT: 0
    property int leaveDuration: 300

    // Words sung so far.
    property int sung: 0
    readonly property int _sungNow: {
        const at = page.pos + 0.03;
        let count = 0;
        while (count < scene.words.length && scene.words[count].t <= at)
            count++;
        return count;
    }
    on_SungNowChanged: if (!scene.leaving) scene.sung = scene._sungNow
    Component.onCompleted: scene.sung = scene._sungNow

    // Whether this scene can take the next line itself instead of leaving.
    function accepts(index: int): bool { return false; }
    function add(index: int, words: var): void {}

    // Stop where it is; the page moves the scene off itself.
    function hold(): void {
        scene.leaving = true;
    }

    function leave(): void {
        if (scene.leaving)
            return;
        scene.leaving = true;
        if (Appearance.animationsEnabled)
            leaveAnimation.start();
        else
            scene.remove();
    }

    SequentialAnimation {
        id: leaveAnimation
        NumberAnimation {
            target: scene; property: "leaveT"; from: 0; to: 1
            duration: scene.leaveDuration; easing.type: Easing.InOutCubic
        }
        ScriptAction { script: scene.remove() }
    }
}
