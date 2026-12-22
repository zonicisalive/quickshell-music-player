pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Mobile: the rows hang from one another on threads. Every word sung sets its
// row swinging, and the rest follow. At the end the threads let go.
FolioScene {
    id: scene
    readonly property real lead: 1.16
    layout: Folio.fit(
        words.map(word => page.room("serif", word)),
        width * page.fill * 0.86, height * page.fill * 0.62,
        { gap: 0.27, lead: lead, center: true, rtl: Folio.isRtl(words), maxSize: height * 0.24 * page.textScale })
    readonly property int rows: layout.words.length > 0 ? layout.words[layout.words.length - 1].row + 1 : 0
    readonly property real rowHeight: layout.size * lead
    readonly property real thread: Math.min(layout.size * 0.5, (height * 0.9 - layout.height) / Math.max(1, rows + 1))
    readonly property var spans: {
        const out = [];
        for (let r = 0; r < rows; r++) {
            const own = layout.words.filter(spot => spot.row === r);
            out.push(Math.max(...own.map(spot => spot.x + spot.w)) - Math.min(...own.map(spot => spot.x)));
        }
        return out;
    }
    leaveDuration: 400

    // Let down from above as the line begins.
    property real drop: 0
    NumberAnimation on drop { from: -1; to: 0; duration: Appearance.animationsEnabled ? 760 : 0; easing.type: Easing.OutBack; easing.overshoot: 1.2 }

    // Each row's hanging point and angle, worked down the chain.
    readonly property var chain: {
        const out = [];
        const first = (height - layout.height - thread * (rows - 1)) / 2;
        let x = width / 2, y = -height * 0.1 + drop * height, angle = 0;
        for (let r = 0; r < rows; r++) {
            // A faint swing of its own when nothing is pushing it.
            const own = (joints.count > r ? joints.itemAt(r)?.angle ?? 0 : 0)
                + Math.sin(page.clock * 1.1 - r * 0.9) * 1.3 * page.moveStrength;
            const length = r === 0 ? first + height * 0.1 : thread;
            const a = own * Math.PI / 180;
            const fromX = x, fromY = y, fromAngle = angle;
            x -= Math.sin(a) * length;
            y += Math.cos(a) * length;
            out.push({ fromX: fromX, fromY: fromY, fromAngle: fromAngle, x: x, y: y, angle: own });
            x -= Math.sin(a) * rowHeight;
            y += Math.cos(a) * rowHeight;
            angle = own;
        }
        return out;
    }

    Repeater {
        id: joints
        model: scene.rows

        Item {
            id: joint
            required property int index
            readonly property int first: scene.layout.words.findIndex(spot => spot.row === index)
            readonly property int count: scene.layout.words.filter(spot => spot.row === joint.index).length
            readonly property int sungHere: Math.max(0, Math.min(count, scene.sung - first))
            property real push: 0
            property real angle: push
            Behavior on angle { enabled: Appearance.animationsEnabled; SpringAnimation { spring: 1.5; damping: 0.09; mass: 1.4 } }
            onSungHereChanged: {
                if (sungHere === 0 || !Appearance.animationsEnabled)
                    return;
                // Weight lands on one side of the row, then the other.
                push = (sungHere <= count / 2 ? -1 : 1) * (4 + 5 * Folio.noise(scene.lineIndex + index, sungHere));
                release.restart();
            }
            Timer { id: release; interval: 110; onTriggered: joint.push = 0 }
        }
    }

    Repeater {
        model: scene.rows

        Item {
            id: row
            required property int index
            readonly property var at: scene.chain[index] ?? ({ fromX: 0, fromY: 0, fromAngle: 0, x: 0, y: 0, angle: 0 })
            readonly property real fall: scene.leaveT * scene.leaveT * scene.height * (1.1 + 0.3 * index)
            // Two threads, from the row above (or the top of the page).
            readonly property real grip: index === 0 ? scene.spans[0] * 0.36 : Math.min(scene.spans[index], scene.spans[index - 1]) * 0.36

            Repeater {
                model: [-1, 1]
                Rectangle {
                    required property int modelData
                    readonly property real a0: row.at.fromAngle * Math.PI / 180
                    readonly property real a1: row.at.angle * Math.PI / 180
                    // From the bottom of the letters above to the top of these.
                    readonly property real tuck: scene.rowHeight * 0.2
                    readonly property real x0: row.at.fromX + modelData * row.grip * Math.cos(a0) + (row.index ? Math.sin(a0) * tuck : 0)
                    readonly property real y0: row.at.fromY + modelData * row.grip * Math.sin(a0) - (row.index ? Math.cos(a0) * tuck : 0)
                    readonly property real x1: row.at.x + modelData * row.grip * Math.cos(a1) - Math.sin(a1) * tuck
                    readonly property real y1: row.at.y + modelData * row.grip * Math.sin(a1) + Math.cos(a1) * tuck
                    x: x0
                    y: y0
                    width: Math.hypot(x1 - x0, y1 - y0)
                    height: 1
                    antialiasing: true
                    transformOrigin: Item.Left
                    rotation: Math.atan2(y1 - y0, x1 - x0) * 180 / Math.PI
                    color: scene.ink
                    opacity: 0.6 * Math.max(0, 1 - scene.leaveT * 5)
                }
            }

            Item {
                x: row.at.x
                y: row.at.y + row.fall
                rotation: row.at.angle + scene.leaveT * (row.index % 2 ? 16 : -16)

                Repeater {
                    model: scene.words
                    FolioText {
                        required property var modelData
                        required property int index
                        readonly property var spot: scene.layout.words[index] ?? scene.nowhere
                        visible: spot.row === row.index
                        page: scene.page
                        size: spot.size
                        text: modelData.text
                        x: spot.x - scene.layout.width / 2
                        height: scene.rowHeight
                        sungWord: modelData
                        tone: scene.ink
                        opacity: index < scene.sung ? 1 : scene.faint(0.13)
                        Behavior on opacity { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 200 } }
                    }
                }
            }
        }
    }
}
