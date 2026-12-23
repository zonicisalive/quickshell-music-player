import QtQuick
import "../services"
import "../common"

// Volume of the song's own player, never of the whole system. A speaker button
// that slides a level out beside it when pointed at; click it to mute, drag the
// level or scroll anywhere on it to set it.
Item {
    id: root

    property color ink: Appearance.colors.colOnLayer0
    property color paper: Appearance.colors.colLayer0
    property color fill: root.ink
    property real size: 34
    property real iconSize: Math.round(size * 0.56)
    // How far the level reaches, and which way.
    property real reach: 84
    property bool toRight: false

    readonly property bool engaged: root._pointed || area.pressed || linger.running
    // Pointed at for a moment, not just passed on the way to a button beside it.
    property bool _pointed: false
    readonly property real level: root._held >= 0 ? root._held : MprisController.volume
    // What a click on a muted player goes back to.
    property real _before: 0.5
    // Set here but not confirmed by the player yet.
    property real _held: -1

    visible: MprisController.canChangeVolume
    height: size
    width: size + reach * open
    property real open: root.engaged ? 1 : 0
    Behavior on open {
        enabled: Appearance.animationsEnabled
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }

    function setLevel(value: real): void {
        root._held = Math.max(0, Math.min(1, value));
        if (!pace.running)
            pace.start();
        settle.restart();
    }
    function nudge(by: real): void {
        // To whole steps of twenty, whatever it was before.
        root.setLevel(Math.round((root.level + by) * 20) / 20);
        linger.restart();
    }
    function toggleMute(): void {
        if (root.level > 0.005) {
            root._before = root.level;
            root.setLevel(0);
        } else {
            root.setLevel(root._before);
        }
        linger.restart();
    }

    // A drag is told to the player a few times a second, not at every pixel.
    Timer {
        id: pace
        interval: 50
        onTriggered: if (root._held >= 0) MprisController.setVolume(root._held)
    }
    Timer {
        id: settle
        interval: 900
        onTriggered: if (!area.pressed) root._held = -1
    }
    // Stays out a moment after the pointer or a key has left it.
    Timer { id: linger; interval: 700 }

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
                root.nudge(steps * 0.05);
            }
        }
    }

    PlayerIconButton {
        id: speaker
        x: root.toRight ? 0 : root.width - width
        size: root.size
        iconSize: root.iconSize
        glyph: root.level <= 0.005 ? "volume_off" : root.level < 0.5 ? "volume_down" : "volume_up"
        tip: Translation.tr("Song volume %1%").arg(Math.round(root.level * 100))
        ink: root.ink
        paper: root.paper
        onClicked: root.toggleMute()
    }

    Item {
        id: slider
        x: root.toRight ? speaker.width : root.width - speaker.width - width
        width: root.reach
        height: root.height
        opacity: root.open
        visible: opacity > 0.01
        // Room at the ends for the dot.
        readonly property real inset: 9
        readonly property real run: width - 2 * inset

        Rectangle {
            x: slider.inset
            anchors.verticalCenter: parent.verticalCenter
            width: slider.run
            height: 4
            radius: 2
            color: ColorUtils.applyAlpha(root.ink, 0.22)
            Rectangle {
                width: parent.width * root.level
                height: parent.height
                radius: 2
                color: root.fill
            }
        }
        Rectangle {
            width: area.pressed ? 14 : 11
            height: width
            radius: width / 2
            x: slider.inset + slider.run * root.level - width / 2
            anchors.verticalCenter: parent.verticalCenter
            color: root.fill
            Behavior on width {
                enabled: Appearance.animationsEnabled
                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            readonly property real pointed: (mouseX - slider.inset) / Math.max(1, slider.run)
            onPressed: root.setLevel(pointed)
            onPositionChanged: if (pressed) root.setLevel(pointed)
            onReleased: { settle.restart(); linger.restart(); }
        }
    }
}
