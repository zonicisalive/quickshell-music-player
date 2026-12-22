pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Ribbon: the line rides through the page on a broad waving band, letter by letter
// along its curve. It glides at one even speed, and is set smaller if that would
// be too fast to read: a band that ran after every word couldn't be followed.
// The next line comes along the same band, behind the last one.
FolioScene {
    id: scene
    function accepts(index: int): bool {
        return !scene.leaving && scene.page.sceneFor(index).section === scene.page.sceneFor(scene.lineIndex).section;
    }
    // The letters of the last line, and how far the band still has to come on.
    property var past: []
    property real behind: 0
    // While the words are being changed: the new line starts at its start, it
    // doesn't run back there from the end of the last one.
    property bool swapping: false
    NumberAnimation { id: comeOn; target: scene; property: "behind"; to: 0; duration: 620; easing.type: Easing.InOutCubic; onFinished: scene.past = [] }
    function add(index: int, words: var): void {
        comeOn.stop();
        const way = scene.rtl ? -1 : 1, was = scene.along + scene.behind;
        const length = scene.ems * scene.size + scene.size * 1.1;
        const old = scene.letters.map(letter => Object.assign({}, letter, { at: letter.at - way * length, past: true }));
        scene.swapping = true;
        scene.words = words;
        scene.sung = scene._sungNow;
        scene.past = old;
        scene.behind = was - way * length - scene.along;
        scene.swapping = false;
        if (Appearance.animationsEnabled) {
            comeOn.start();
        } else {
            scene.behind = 0;
            scene.past = [];
        }
    }

    // How long the line is, in ems, and in seconds.
    readonly property real ems: words.reduce((sum, word) => {
        const text = scene.page.shape("heavy", word.text);
        return sum + scene.page.em("heavy", text) + 0.07 * (Folio.letters(text).length - 1);
    }, 0.34 * Math.max(0, words.length - 1))
    readonly property real begins: words[0]?.t ?? 0
    readonly property real lasts: {
        const last = scene.words[scene.words.length - 1];
        return last ? Math.max(0.6, last.t + last.d - scene.begins) : 1;
    }
    readonly property real room: width * 0.84
    readonly property real size: {
        const most = Math.min(height * 0.25, width * 0.15) * page.textScale;
        const easy = (scene.room + scene.width * 0.42 * scene.lasts) / Math.max(1, scene.ems);
        return Math.min(most, Math.max(width * 0.055, easy));
    }
    property real band: size
    Behavior on band { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 500; easing.type: Easing.InOutCubic } }
    readonly property bool rtl: Folio.isRtl(words)
    // Every letter with the middle of its place along the band.
    readonly property var letters: {
        const out = [];
        let x = 0;
        scene.words.forEach((word, w) => {
            const text = scene.page.shape("heavy", word.text), parts = Folio.letters(text);
            const from = x, ems = scene.page.em("heavy", text) + 0.07 * (parts.length - 1), first = out.length;
            let before = "";
            for (const part of parts) {
                before += part;
                const wide = scene.page.em("heavy", part), room = 0.07 * (out.length - first);
                out.push({ text: part, word: w, size: scene.size, past: false, key: word.key === true, at: (from + scene.page.em("heavy", before) - wide / 2 + room) * scene.size });
            }
            x += ems + 0.34;
        });
        return scene.rtl ? out.map(letter => Object.assign(letter, { at: -letter.at })) : out;
    }
    // What is in the middle of the page.
    readonly property real over: Math.max(0, ems * size - room)
    property real through: over > 0 ? Math.max(0, Math.min(1, (page.pos - begins) / lasts)) : 0.5
    Behavior on through { enabled: Appearance.animationsEnabled && scene.over > 0 && !scene.swapping; SmoothedAnimation { duration: 260; velocity: -1 } }
    readonly property real along: (rtl ? -1 : 1) * (ems * size / 2 + over * (through - 0.5))

    leaveDuration: 460
    property real open: Appearance.animationsEnabled ? 0 : 1
    NumberAnimation on open { running: Appearance.animationsEnabled; from: 0; to: 1; duration: 520; easing.type: Easing.OutCubic }
    readonly property real run: leaveT * leaveT * width * 1.2

    // ── The curve ────────────────────────────────────────────────────────
    readonly property real high1: height * (0.12 + 0.008 * page.pulse) * (0.35 + 0.65 * open)
    readonly property real high2: height * 0.022
    readonly property real wave1: Math.PI * 2 / Math.max(1, width * 1.05)
    readonly property real wave2: Math.PI * 2 / Math.max(1, width * 0.62)
    // Barely drifting, and at one speed: the clock has run for hours, so times
    // anything that changes with the music it would throw the wave about.
    readonly property real phase1: lineIndex * 1.7 - page.clock * 0.09
    readonly property real phase2: lineIndex * 2.9 + page.clock * 0.06
    readonly property real middle: height * 0.5

    readonly property var all: past.concat(letters)
    // Where each letter is now, stepping out along the curve from the middle.
    readonly property var places: {
        const list = scene.all, out = new Array(list.length), W = scene.width;
        const step = Math.max(4, scene.size * 0.25), far = W * 0.62;
        // Read once: this runs for every letter on every frame.
        const at = scene.along + scene.behind, middle = scene.middle, sin = Math.sin, cos = Math.cos, sqrt = Math.sqrt;
        const a = scene.high1, b = scene.high2, k = scene.wave1, l = scene.wave2, p = scene.phase1, q = scene.phase2;
        const ak = a * k, bl = b * l;
        const walk = way => {
            let x = W / 2, s = 0;
            const picks = [];
            for (let i = 0; i < list.length; i++) {
                const gap = list[i].at - at;
                if (way > 0 ? gap >= 0 : gap < 0)
                    picks.push({ i: i, s: Math.abs(gap) });
            }
            picks.sort((a, b) => a.s - b.s);
            for (const pick of picks) {
                while (s < pick.s && Math.abs(x - W / 2) < far) {
                    const d = Math.min(step, pick.s - s), slope = ak * cos(x * k + p) + bl * cos(x * l + q);
                    x += way * d / sqrt(1 + slope * slope);
                    s += d;
                }
                // The rest are further out still.
                if (Math.abs(x - W / 2) >= far)
                    break;
                out[pick.i] = {
                    x: x, y: middle + a * sin(x * k + p) + b * sin(x * l + q),
                    angle: Math.atan(ak * cos(x * k + p) + bl * cos(x * l + q)) * 180 / Math.PI
                };
            }
        };
        walk(1);
        walk(-1);
        return out;
    }

    // Past the edges, so the camera never shows the band's end.
    ShaderEffect {
        readonly property real spare: scene.slot?.sliding ? 0 : scene.width * 0.08
        x: -spare
        y: -scene.page.stageTop - spare
        width: scene.width + 2 * spare
        height: scene.page.height + 2 * spare
        opacity: 1 - scene.leaveT * scene.leaveT
        fragmentShader: "ribbon.qsb"
        property size size: Qt.size(width, height)
        property color ink: scene.ink
        property real middle: scene.middle - y
        property real high1: scene.high1
        property real high2: scene.high2
        property real wave1: scene.wave1
        property real wave2: scene.wave2
        property real phase1: scene.phase1 - spare * scene.wave1
        property real phase2: scene.phase2 - spare * scene.wave2
        property real thick: scene.band * 1.42 * (0.25 + 0.75 * scene.open) * (1 - scene.leaveT * scene.leaveT)
        property real reach: (width + soft) * Math.min(1, scene.open * 1.15)
        property real soft: scene.width * 0.22
    }

    Repeater {
        model: scene.all

        FolioText {
            id: letter
            required property var modelData
            required property int index
            readonly property var spot: scene.places[index] ?? null
            readonly property bool lit: modelData.past || modelData.word < scene.sung
            property real t: lit ? 1 : 0
            Behavior on t { enabled: Appearance.animationsEnabled; SpringAnimation { spring: 3; damping: 0.2; epsilon: 0.005 } }
            page: scene.page
            face: "heavy"
            size: modelData.size
            text: modelData.text
            tone: modelData.key ? scene.page.accentFor(scene.paper) : scene.paper
            visible: spot !== null && opacity > 0
            x: (spot?.x ?? 0) - width / 2 - scene.run * (scene.rtl ? -1 : 1)
            y: (spot?.y ?? 0) - height / 2
            rotation: spot?.angle ?? 0
            scale: 0.86 + 0.14 * t
            opacity: !scene ? 0 : Math.max(0, Math.min(1, 0.38 + 0.62 * t)) * Math.max(0, scene.open * 2 - 1) * Math.max(0, 1 - scene.leaveT * 1.5)
        }
    }
}
