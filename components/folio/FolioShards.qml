pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "../../common"
import "folio.js" as Folio

// Shards: splinters of the page's folds fly together and leave a word where
// they meet. At the end every word breaks up again.
FolioScene {
    id: scene
    layout: Folio.fit(
        words.map(word => page.room("serifBold", word)),
        width * page.fill * 0.96, height * page.fill * 0.84,
        { gap: 0.27, lead: 1.14, center: true, rtl: Folio.isRtl(words), maxSize: height * 0.36 * page.textScale })
    leaveDuration: 480

    Item {
        anchors.centerIn: parent
        width: scene.layout.width
        height: scene.layout.height

        FolioAhead { host: scene; face: "serifBold" }
        Repeater {
            model: scene.words

            Item {
                id: word
                required property var modelData
                required property int index
                readonly property var spot: scene.layout.words[index] ?? scene.nowhere
                property real t: index < scene.sung ? 1 : 0
                Behavior on t { enabled: Appearance.animationsEnabled; NumberAnimation { duration: 460; easing.type: Easing.OutCubic } }
                // 0 whole, 1 fully scattered.
                readonly property real apart: scene.leaving ? Math.max(1 - t, scene.leaveT) : 1 - t
                x: spot.x
                y: spot.y
                width: spot.w
                height: spot.h
                transform: FolioSway {
                    page: scene.page; seed: word.index; size: word.spot.size
                    w: word.width; h: word.height; landed: word.index < scene.sung; rise: 0.4
                }

                FolioText {
                    page: scene.page
                    face: "serifBold"
                    size: word.spot.size
                    text: word.modelData.text
                    height: word.height
                    sungWord: word.modelData
                    tone: scene.ink
                    opacity: Math.max(0, 1 - word.apart * 2.4)
                }

                Shape {
                    visible: word.apart > 0.01 && word.apart < 0.99
                    preferredRendererType: Shape.CurveRenderer
                    opacity: Math.min(1, (1 - word.apart) * 3)

                    ShapePath {
                        strokeColor: "transparent"
                        fillColor: scene.ink
                        PathMultiline {
                            paths: {
                                if (word.apart <= 0.01 || word.apart >= 0.99)
                                    return [];
                                const out = [];
                                const size = word.spot.size;
                                for (let i = 0; i < 7; i++) {
                                    const seed = word.index * 13 + i;
                                    const angle = (i + Folio.noise(seed, 1)) / 7 * Math.PI * 2;
                                    const far = size * (0.8 + 2.2 * Folio.noise(seed, 2)) * word.apart;
                                    const cx = word.width * (0.15 + 0.7 * Folio.noise(seed, 3)) + Math.cos(angle) * far;
                                    const cy = word.height / 2 + Math.sin(angle) * far;
                                    const r = size * (0.12 + 0.26 * Folio.noise(seed, 4)) * Math.sin(Math.PI * Math.min(1, word.apart * 1.1 + 0.05));
                                    const spin = angle + word.apart * 4 * (i % 2 ? 1 : -1);
                                    const points = [];
                                    for (let c = 0; c < 4; c++) {
                                        const a = spin + (c % 3) * 2.1 + (c % 3 === 1 ? 0.5 : 0);
                                        const reach = c % 3 === 0 ? r * 1.5 : r;
                                        points.push(Qt.point(cx + Math.cos(a) * reach, cy + Math.sin(a) * reach));
                                    }
                                    out.push(points);
                                }
                                return out;
                            }
                        }
                    }
                }
            }
        }
    }
}
