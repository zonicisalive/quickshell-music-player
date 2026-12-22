pragma ComponentBehavior: Bound

import QtQuick
import "../../common"

// Tower: the whole song winds round a post. The view swoops in from outside to
// the row being sung, and climbs down the stair from row to row.
FolioScene {
    id: scene
    property int current: lineIndex
    leaveDuration: 520
    opacity: 1 - leaveT * leaveT

    Component.onCompleted: tower.build()

    function accepts(index: int): bool {
        return !scene.leaving && index <= tower.to && scene.page.sceneFor(index).section === scene.page.sceneFor(scene.lineIndex).section;
    }
    function add(index: int, words: var): void {
        scene.current = index;
        scene.words = words;
    }

    property real entry: Appearance.animationsEnabled ? 1 : 0
    NumberAnimation on entry { running: Appearance.animationsEnabled; from: 1; to: 0; duration: 1000; easing.type: Easing.OutQuint }

    FolioStack {
        id: tower
        page: scene.page
        ink: scene.ink
        from: scene.lineIndex - 7
        to: scene.lineIndex + 11
        line: scene.current
        sung: scene.sung
        front: {
            let found = -1;
            for (let i = 0; i < rows.length; i++) {
                const row = rows[i];
                if (row.line === scene.current && (found < 0 || row.first < scene.sung))
                    found = i;
            }
            return Math.max(0, found);
        }
        away: Math.min(1, scene.entry + scene.leaveT)
        spin: 150 * scene.entry - 120 * scene.leaveT
    }
}
