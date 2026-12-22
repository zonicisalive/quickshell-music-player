pragma ComponentBehavior: Bound

import QtQuick
import "../../common"
import "folio.js" as Folio

// Fold: the line is printed on a folded sheet that opens a panel at a time,
// and folds itself back up.
FolioScene {
    id: scene
    readonly property real lead: 1.36
    layout: Folio.fit(
        words.map(word => page.room("serif", word)),
        width * page.fill * 0.84, height * page.fill * 0.88,
        { gap: 0.27, lead: lead, center: true, rtl: Folio.isRtl(words), maxSize: height * 0.3 * page.textScale })
    readonly property int rows: layout.words.length > 0 ? layout.words[layout.words.length - 1].row + 1 : 0
    readonly property real pad: layout.size * 0.5
    leaveDuration: 460

    function sheetOf(count: int): var {
        return { x: (width - layout.width) / 2 - pad, y: (height - layout.height) / 2, w: layout.width + 2 * pad,
                 h: layout.size * lead * count, angle: 0, radius: 0, ink: 1, alpha: 0.1 };
    }
    function arrival(): var { return sheetOf(1); }
    function departure(): var { return sheetOf(Math.max(1, (layout.words[Math.max(0, sung - 1)]?.row ?? 0) + 1)); }

    Item {
        anchors.centerIn: parent
        width: scene.layout.width + 2 * scene.pad
        height: scene.layout.height
        // The sheet hangs as one piece.
        transform: FolioSway {
            page: scene.page; seed: scene.lineIndex; size: scene.layout.size * 1.6
            w: scene.layout.width; h: scene.layout.height
        }

        Repeater {
            model: scene.rows

            Item {
                id: panel
                required property int index
                readonly property var own: scene.layout.words.filter(spot => spot.row === panel.index)
                readonly property int first: scene.layout.words.indexOf(own[0])
                property real t: scene.sung > first || scene.quick > 0.5 ? 1 : 0
                Behavior on t { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
                // The last panel folds away first.
                readonly property real shut: Math.max(0, Math.min(1, scene.leaveT * (1 + scene.rows * 0.4) - (scene.rows - 1 - index) * 0.4))
                readonly property real angle: 92 * (1 - t) + 92 * shut
                y: own[0].y
                width: (parent?.width ?? 0)
                height: scene.layout.size * scene.lead
                // Edge on, a panel is only a stray line.
                visible: angle < 84
                transform: Rotation {
                    origin.x: panel.width / 2
                    axis { x: 1; y: 0; z: 0 }
                    // Alternate panels swing from the front and from behind.
                    angle: panel.index % 2 ? panel.angle : -panel.angle
                }

                Rectangle {
                    anchors.fill: parent
                    antialiasing: true
                    color: Qt.alpha(scene.ink, (panel.index % 2 ? 0.13 : 0.06) + 0.4 * Math.max(0, panel.angle) / 92)
                }

                Repeater {
                    model: panel.own
                    FolioText {
                        required property var modelData
                        required property int index
                        page: scene.page
                        size: modelData.size
                        text: scene.words[panel.first + index].text
                        x: modelData.x + scene.pad
                        height: panel.height
                        sungWord: scene.words[panel.first + index]
                        tone: scene.ink
                        opacity: panel.first + index < scene.sung ? 1 : scene.faint(0.16)
                        Behavior on opacity { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 240 } }
                    }
                }
            }
        }
    }
}
