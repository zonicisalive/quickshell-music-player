import QtQuick
import "../../common"
import "folio.js" as Folio

// The page itself: flat paper, lit in the middle, with folds of facets
// gathering at its edges.
Item {
    id: ground
    property color paper: "#ccd2cf"
    property bool dark: false
    // 0..1 on a beat: the folds deepen.
    property real pulse: 0
    // Changes with every line; the folds shift a little each time.
    property int step: 0
    // Whether the page calls slide() from a timer of its own.
    property bool led: false
    function slide(now: double): void { sliding.step(now); }
    clip: true

    // They are painted once a size and only shown in another strength as the page
    // changes tone: painting them takes a slow computer long enough to be seen.
    // The paper is under them in the same go: over a whole screen every layer counts.
    ShaderEffect {
        id: folds
        blending: false
        property color paper: ground.paper
        property real much: 0.86 + 0.14 * ground.pulse
        // Larger than the page, so it can shift without showing an edge.
        readonly property real spare: Math.max(ground.width, ground.height) * 0.05
        width: ground.width + 2 * spare
        height: ground.height + 2 * spare
        x: spare * (0.9 * shiftX - 1)
        y: spare * (0.9 * shiftY - 1)
        // It slides over in 1.4 s, by a timer: so slow and faint a thing needn't
        // have the page drawn on every refresh of a fast screen.
        property real shiftX: 0
        property real shiftY: 0
        Component.onCompleted: {
            folds.shiftX = Folio.noise(ground.step, 1) * 2 - 1;
            folds.shiftY = Folio.noise(ground.step, 2) * 2 - 1;
        }
        Connections {
            target: ground
            function onStepChanged(): void { sliding.begin(); }
        }
        Timer {
            id: sliding
            property bool on: false
            running: sliding.on && !ground.led
            property double began: 0
            property var from: [0, 0]
            property var to: [0, 0]
            interval: 16
            repeat: true
            function begin(): void {
                sliding.from = [folds.shiftX, folds.shiftY];
                sliding.to = [Folio.noise(ground.step, 1) * 2 - 1, Folio.noise(ground.step, 2) * 2 - 1];
                sliding.began = Date.now();
                sliding.on = Appearance.animationsEnabled && ground.visible;
                if (!sliding.on) {
                    folds.shiftX = sliding.to[0];
                    folds.shiftY = sliding.to[1];
                }
            }
            onTriggered: sliding.step(Date.now())
            function step(now: double): void {
                if (!sliding.on)
                    return;
                const left = 1 - Math.max(0, Math.min(1, (now - sliding.began) / 1400)), done = 1 - left * left * left;
                folds.shiftX = sliding.from[0] + (sliding.to[0] - sliding.from[0]) * done;
                folds.shiftY = sliding.from[1] + (sliding.to[1] - sliding.from[1]) * done;
                sliding.on = left > 0;
            }
        }
        scale: 1 + 0.03 * ground.pulse
        property var source: sheet
        property real shade: ground.dark ? 0.384 : 0.34
        property real shine: ground.dark ? 0.132 : 0.442
        fragmentShader: "folds.qsb"
    }
    Canvas {
        id: sheet
        width: folds.width
        height: folds.height
        opacity: 0
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || height <= 0)
                return;
            const cell = Math.max(38, Math.min(width, height) / 5);
            const cols = Math.ceil(width / cell) + 1, rows = Math.ceil(height / cell) + 1;
            const at = (c, r) => ({
                x: (c - 0.25 + (Folio.noise(c, r) - 0.5) * 0.8) * cell,
                y: (r - 0.25 + (Folio.noise(r + 50, c) - 0.5) * 0.8) * cell
            });
            const facet = (a, b, c, seed) => {
                const mx = (a.x + b.x + c.x) / 3 / width - 0.5;
                const my = (a.y + b.y + c.y) / 3 / height - 0.42;
                // Clear in the middle, deepest along the foot of the page.
                const edge = Math.max(0, Math.min(1, Math.hypot(mx * 1.1, my * (my > 0 ? 1.5 : 1.1)) * 2.1 - 0.5));
                const tone = Folio.noise(seed, 9) - 0.42;
                const much = edge * Math.abs(tone);
                ctx.fillStyle = tone > 0 ? Qt.rgba(much, 0, 0, 1) : Qt.rgba(0, much, 0, 1);
                ctx.beginPath();
                ctx.moveTo(a.x, a.y);
                ctx.lineTo(b.x, b.y);
                ctx.lineTo(c.x, c.y);
                ctx.closePath();
                ctx.fill();
            };
            for (let r = 0; r < rows; r++) {
                for (let c = 0; c < cols; c++) {
                    const p = at(c, r), q = at(c + 1, r), s = at(c, r + 1), t = at(c + 1, r + 1);
                    facet(p, q, s, r * 97 + c * 2);
                    facet(q, t, s, r * 97 + c * 2 + 1);
                }
            }
        }
    }
}
