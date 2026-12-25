pragma ComponentBehavior: Bound

import QtQuick
import "feel.js" as Feel

// The sparks, drops, hearts and the like about a word that shows what it means; see
// feel.js. Behind the letters, so they can always be read.
Item {
    id: feel
    required property var actor
    required property string kind
    required property real size
    required property color tone
    required property int seed
    readonly property string shape: Feel.bits[kind][0]
    // Fewer where the page is kept light.
    readonly property int count: Math.ceil(Feel.bits[kind][1] * (actor.page.light ? 0.5 : 1))
    anchors.fill: parent
    z: -1

    Repeater {
        model: feel.count
        Item {
            id: bit
            required property int index
            readonly property var at: Feel.bit(feel.kind, index, feel.count, feel.actor.life, feel.seed)
            readonly property real s: feel.size * at.s
            readonly property real turn: at.turn ?? 1
            x: feel.width * (0.5 + at.x) + feel.size * at.dx
            y: feel.height / 2 + feel.size * at.y
            opacity: Math.max(0, at.a)
            visible: opacity > 0.01 && s > 0.5
            rotation: at.r
            Loader {
                sourceComponent: ({ spark: round, dot: round, puff: round, flake: flake, heart: heart, star: star, coin: coin, note: note, bird: bird, shard: shard,
                    drop: tall, streak: tall, ray: long, dash: long })[feel.shape]
            }
            Component { id: round; Rectangle { x: -width / 2; y: -width / 2; width: bit.s; height: width; radius: width / 2; color: feel.tone; antialiasing: true } }
            Component { id: tall; Rectangle { x: -width / 2; y: -height / 2; width: Math.max(1.5, feel.size * 0.045); height: bit.s; radius: width / 2; color: feel.tone; antialiasing: true } }
            Component { id: long; Rectangle { x: -width / 2; y: -height / 2; width: bit.s; height: Math.max(1.5, feel.size * 0.045); radius: height / 2; color: feel.tone; antialiasing: true } }
            Component { id: shard; Rectangle { x: -width / 2; y: -height / 2; width: bit.s; height: bit.s * 0.42; radius: height * 0.2; color: feel.tone; antialiasing: true } }
            Component {
                id: flake
                Item {
                    Repeater { model: 3; Rectangle { required property int index; x: -width / 2; y: -height / 2; width: bit.s; height: Math.max(1.2, bit.s * 0.13); radius: height / 2; rotation: index * 60; color: feel.tone; antialiasing: true } }
                }
            }
            Component {
                id: star
                Item {
                    Repeater { model: 4; Rectangle { required property int index; readonly property bool main: index < 2; x: -width / 2; y: -height / 2; width: bit.s * (main ? 1 : 0.5); height: Math.max(1.2, bit.s * 0.1); radius: height / 2; rotation: main ? index * 90 : index * 90 + 45; color: feel.tone; antialiasing: true } }
                }
            }
            Component {
                id: heart
                Item {
                    Rectangle { x: -width / 2; y: -height / 2; width: bit.s * 0.6; height: width; rotation: 45; color: feel.tone; antialiasing: true }
                    Repeater { model: 2; Rectangle { required property int index; x: (index ? 1 : -1) * bit.s * 0.212 - width / 2; y: -bit.s * 0.212 - height / 2; width: bit.s * 0.6; height: width; radius: width / 2; color: feel.tone; antialiasing: true } }
                }
            }
            Component {
                id: coin
                Rectangle {
                    x: -width / 2; y: -height / 2
                    width: Math.max(2, bit.s * Math.abs(bit.turn)); height: bit.s; radius: width / 2
                    color: Qt.alpha(feel.tone, 0.3)
                    border { width: Math.max(1.2, bit.s * 0.12); color: feel.tone }
                    antialiasing: true
                }
            }
            Component {
                id: note
                Item {
                    Rectangle { x: -bit.s * 0.3; y: bit.s * 0.2; width: bit.s * 0.42; height: bit.s * 0.3; radius: height / 2; rotation: -18; color: feel.tone; antialiasing: true }
                    Rectangle { x: bit.s * 0.03; y: -bit.s * 0.5; width: Math.max(1.2, bit.s * 0.08); height: bit.s * 0.84; color: feel.tone; antialiasing: true }
                    Rectangle { x: bit.s * 0.05; y: -bit.s * 0.46; width: bit.s * 0.34; height: bit.s * 0.12; radius: height / 2; rotation: 24; transformOrigin: Item.Left; color: feel.tone; antialiasing: true }
                }
            }
            Component {
                id: bird
                Item {
                    Repeater { model: 2; Rectangle { required property int index; x: index ? 0 : -width; y: -height / 2; width: bit.s * 0.5; height: Math.max(1.5, bit.s * 0.13); radius: height / 2; transformOrigin: index ? Item.Left : Item.Right; rotation: (index ? -1 : 1) * (18 + 24 * bit.turn); color: feel.tone; antialiasing: true } }
                }
            }
        }
    }
}
