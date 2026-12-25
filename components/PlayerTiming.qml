import QtQuick
import "../services"
import "../common"

// How early or late the lyrics are, by ear: a button that slides three more out
// beside it when pointed at, a tenth of a second earlier, back to none, a tenth
// later. It is for the song that is playing only. Scrolling on it does the same.
Item {
    id: root

    property color ink: Appearance.colors.colOnLayer0
    property color paper: Appearance.colors.colLayer0
    property real size: 34
    property real iconSize: Math.round(size * 0.54)

    readonly property real nudged: LyricsService.nudge
    readonly property bool engaged: root._pointed || linger.running
    // Pointed at for a moment, not just passed on the way to a button beside it.
    property bool _pointed: false

    visible: LyricsService.status === "ok" && LyricsService.lyricsLines.length > 0
    height: size
    width: main.width + row.implicitWidth * open
    property real open: root.engaged ? 1 : 0
    Behavior on open {
        enabled: Appearance.animationsEnabled
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }

    function signed(value: real): string {
        return (value < 0 ? "\u2212" : value > 0 ? "+" : "") + Math.abs(value).toFixed(1);
    }
    function nudge(by: real): void {
        LyricsService.nudgeBy(by);
        linger.restart();
    }

    // Stays out a moment after the pointer or a key has left it.
    Timer { id: linger; interval: 900 }
    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (!hovered && root._pointed) {
                root._pointed = false;
                linger.restart();
            }
        }
    }
    Timer {
        interval: 200
        running: hover.hovered && !root._pointed
        onTriggered: root._pointed = true
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property real turned: 0
        onWheel: event => {
            turned += event.angleDelta.y;
            const steps = Math.trunc(turned / 120);
            if (steps !== 0) {
                turned -= steps * 120;
                root.nudge(steps * 0.1);
            }
        }
    }

    Item {
        width: root.width - main.width
        height: root.height
        clip: root.open < 1
        opacity: root.open
        visible: opacity > 0.01

        Row {
            id: row
            anchors.right: parent.right
            height: parent.height

            PlayerIconButton {
                size: root.size
                iconSize: root.iconSize
                glyph: "remove"
                tip: Translation.tr("Lyrics 0.1 s earlier (now %1 s)").arg(root.signed(root.nudged))
                ink: root.ink
                paper: root.paper
                onClicked: root.nudge(-0.1)
            }
            PlayerIconButton {
                size: root.size
                iconSize: root.iconSize
                glyph: "restart_alt"
                tip: Translation.tr("Reset lyric timing")
                enabled: root.nudged !== 0
                opacity: enabled ? 1 : 0.45
                ink: root.ink
                paper: root.paper
                onClicked: root.nudge(-root.nudged)
            }
            PlayerIconButton {
                size: root.size
                iconSize: root.iconSize
                glyph: "add"
                tip: Translation.tr("Lyrics 0.1 s later (now %1 s)").arg(root.signed(root.nudged))
                ink: root.ink
                paper: root.paper
                onClicked: root.nudge(0.1)
            }
        }
    }

    // Lit once it is anything.
    PlayerIconButton {
        id: main
        x: root.width - width
        size: root.size
        iconSize: root.iconSize
        glyph: "timer"
        lit: root.nudged !== 0
        tip: root.nudged === 0 ? Translation.tr("Lyric timing, for this song")
            : root.nudged < 0 ? Translation.tr("Lyrics %1 s earlier, for this song").arg((-root.nudged).toFixed(1))
            : Translation.tr("Lyrics %1 s later, for this song").arg(root.nudged.toFixed(1))
        ink: root.ink
        paper: root.paper
        onClicked: linger.restart()
    }
}
