pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Flight: the words stand about in space, a few on each board, turned every
// which way, and the view flies from one to the next.
FolioScene {
    id: scene
    readonly property real most: Math.min(height * 0.36, width * 0.24) * page.textScale
    // Boards of the lines so far; `spots` runs alongside with where they stand.
    property var boards: []
    property int counter: 0
    readonly property var here: {
        let found = null;
        for (const board of scene.boards) {
            if (!found || board.reached)
                found = board;
        }
        return found;
    }

    leaveDuration: 380
    opacity: 1 - leaveT

    Component.onCompleted: scene.set(scene.words)

    function accepts(index: int): bool {
        return !scene.leaving && scene.page.sceneFor(index).section === scene.page.sceneFor(scene.lineIndex).section;
    }
    function add(index: int, words: var): void {
        for (const board of scene.boards)
            board.over = true;
        for (const board of scene.boards.slice(0, -3))
            board.destroy();
        scene.boards = scene.boards.slice(-3);
        scene.words = words;
        scene.set(words);
    }

    function set(words: var): void {
        const ems = words.map(word => scene.page.room("heavy", word));
        const list = scene.boards.slice();
        for (const piece of Folio.pieces(ems, 5.2, 0.28)) {
            const n = scene.counter++;
            const seed = scene.lineIndex * 13 + n;
            const last = list[list.length - 1];
            const size = Math.min(scene.most, scene.width * scene.page.fill * 0.92 / Math.max(0.5, piece.width));
            const w = piece.width * size, h = size * 1.1;
            // Always a good turn away from the last board.
            const side = n % 2 ? 1 : -1;
            const yaw = last ? side * (24 + 30 * Folio.noise(seed, 1)) : 0;
            const pitch = last ? (Folio.noise(seed, 2) - 0.5) * 44 : 0;
            const roll = last ? (Folio.noise(seed, 3) - 0.5) * 24 : 0;
            const stand = Folio.chain([Folio.turnedY(yaw), Folio.turnedX(pitch), Folio.turnedZ(roll)]);
            let at = { x: 0, y: 0, z: 0 };
            if (last) {
                // Only the last board stays in sight. Seen from the new one it is
                // up or down to one side and further back, out of the way.
                const step = Folio.carried(stand,
                    side * (w * 0.35 + last.w * 0.3), (Folio.noise(seed, 4) < 0.5 ? 1 : -1) * (h * 0.75 + last.h * 0.7), scene.width * 0.42);
                at = { x: last.at.x + step.x, y: last.at.y + step.y, z: last.at.z + step.z };
            }
            list.push(boardComponent.createObject(yard, {
                words: words.slice(piece.first, piece.last + 1), first: piece.first, size: size, w: w, h: h,
                at: at, yaw: yaw, pitch: pitch, roll: roll,
                place: Folio.chain([Folio.moved(at.x, at.y, at.z), stand])
            }));
        }
        scene.boards = list;
    }

    sweeps: true
    FrameAnimation {
        id: follow
        running: scene.page.blurring
        property var board: null
        property real lastX: 0
        property real lastY: 0
        onTriggered: {
            const board = scene.here, v = room.view;
            if (!board)
                return;
            const at = board.at;
            const w = v[12] * at.x + v[13] * at.y + v[14] * at.z + v[15];
            const x = (v[0] * at.x + v[1] * at.y + v[2] * at.z + v[3]) / Math.max(0.1, w);
            const y = (v[4] * at.x + v[5] * at.y + v[6] * at.z + v[7]) / Math.max(0.1, w);
            // A new board is first seen from where the last one was.
            const same = board === follow.board;
            scene.sweepX = same ? (x - lastX) / Math.max(0.004, frameTime) : 0;
            scene.sweepY = same ? (y - lastY) / Math.max(0.004, frameTime) : 0;
            follow.board = board;
            lastX = x;
            lastY = y;
        }
    }

    component Fly: Behavior {
        enabled: Appearance.animationsEnabled && scene.boards.length > 0
        SpringAnimation { spring: 1.5; damping: 0.255; epsilon: 0.02 }
    }

    FolioSpace {
        id: room
        aimX: scene.here?.at.x ?? 0
        aimY: scene.here?.at.y ?? 0
        aimZ: scene.here?.at.z ?? 0
        Fly on aimX {}
        Fly on aimY {}
        Fly on aimZ {}

        property real eyeYaw: -(scene.here?.yaw ?? 0)
        property real eyePitch: -(scene.here?.pitch ?? 0)
        property real eyeRoll: -(scene.here?.roll ?? 0)
        Fly on eyeYaw {}
        Fly on eyePitch {}
        Fly on eyeRoll {}
        // Never quite square on.
        yaw: eyeYaw + 9 * Math.sin(scene.page.clock * 0.55 + scene.lineIndex) * Math.min(1.4, scene.page.moveStrength)
        pitch: eyePitch + 5 * Math.sin(scene.page.clock * 0.43 + 2) * Math.min(1.4, scene.page.moveStrength)
        roll: eyeRoll
        zoom: 1 + 0.03 * scene.page.pulse + scene.leaveT * 1.5

        Item { id: yard }
    }

    Component {
        id: boardComponent
        FolioPlane {
            space: room
            id: board
            required property var words
            required property int first
            required property real size
            required property real w
            required property real h
            required property var at
            required property real yaw
            required property real pitch
            required property real roll
            property bool over: false
            readonly property int sung: over ? words.length : Math.max(0, Math.min(words.length, scene.sung - first))
            readonly property bool reached: over || sung > 0
            readonly property int behind: scene.boards.indexOf(scene.here) - scene.boards.indexOf(board)
            readonly property real near: room.nearness(at.x, at.y, at.z)
            // Seen from behind its words would be the wrong way round.
            readonly property bool facing: room.faces(board.place)
            width: w
            height: h
            visible: reached && opacity > 0.01 && near < 0.6
            opacity: !reached || !facing ? 0 : behind > 1 ? 0 : near > 0.3 ? Math.max(0, (0.6 - near) / 0.3) : behind > 0 ? 0.34 : 1
            Behavior on opacity { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 240 } }

            readonly property bool rtl: Folio.isRtl(words)
            Row {
                spacing: board.size * 0.28
                layoutDirection: board.rtl ? Qt.RightToLeft : Qt.LeftToRight
                width: parent.width
                Repeater {
                    model: board.words
                    FolioText {
                        required property var modelData
                        required property int index
                        page: scene.page
                        face: "heavy"
                        size: board.size
                        text: scene.page.shape("heavy", modelData.text)
                        width: scene.page.room("heavy", modelData) * board.size
                        horizontalAlignment: Text.AlignLeft
                        height: board.h
                        sungWord: modelData
                        tone: scene.ink
                        opacity: index < board.sung ? 1 : 0.18
                        Behavior on opacity { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 160 } }
                    }
                }
            }
        }
    }
}
