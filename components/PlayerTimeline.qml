pragma ComponentBehavior: Bound

import QtQuick
import "../common"

// The song as a ruled line: what has played is drawn heavy, and small ticks can
// mark where each lyric starts. Drag anywhere to seek; the seek is sent once, on
// release, since every one of them makes the player jump and re-buffer.
Item {
    id: root

    required property real position
    required property real length
    property bool canSeek: true
    property bool isPlaying: false

    property color ink: Appearance.colors.colOnLayer0
    property color fill: root.ink
    property real thickness: 2
    property real activeThickness: 6
    property real handleSize: activeThickness * 2 + 2
    // Seconds to mark along the line.
    property var marks: []
    // Text for the bubble over the pointer, from a time in seconds. None, none.
    property var describe: null

    signal seekRequested(real seconds)

    readonly property bool engaged: area.containsMouse || area.pressed
    readonly property bool dragging: area.pressed
    // The time under the pointer, or being dragged to; otherwise the position.
    readonly property real pointed: root.length * Math.max(0, Math.min(1, area.mouseX / Math.max(1, root.width)))
    readonly property real previewPosition: root._held >= 0 ? root._held : root.position

    // A time to stay at until the player catches up with it.
    property real _held: -1

    readonly property real share: root.length > 0
        ? Math.max(0, Math.min(1, root.previewPosition / root.length)) : 0
    // As it plays, the line grows by a fraction of a pixel at a time; only a jump
    // needs gliding over. Always gliding, it had the whole view drawn anew on
    // every refresh of the screen.
    property real shownShare: 0
    onShareChanged: root.follow()
    onWidthChanged: root.follow()
    Component.onCompleted: root.follow()
    function follow(): void {
        const far = Math.abs(root.share - root.shownShare) * root.width;
        if (far > 3 && root.isPlaying && root._held < 0 && Appearance.animationsEnabled) {
            if (!glide.running)
                glide.restart();
        } else if (!glide.running || root._held >= 0) {
            glide.stop();
            if (far >= 0.2 || root.share === 0)
                root.shownShare = root.share;
        }
    }
    NumberAnimation { id: glide; target: root; property: "shownShare"; to: root.share; duration: 320 }

    onPositionChanged: {
        if (!area.pressed && root._held >= 0 && Math.abs(root.position - root._held) < 1.5)
            root._held = -1;
    }
    Timer {
        id: settle
        interval: 1200
        onTriggered: root._held = -1
    }
    // Wheel steps add up and are sent together.
    Timer {
        id: wheelSeek
        interval: 180
        onTriggered: root._send()
    }

    function _send(): void {
        if (root._held < 0)
            return;
        settle.restart();
        root.seekRequested(root._held);
    }

    readonly property real lineHeight: root.engaged && root.canSeek ? root.activeThickness : root.thickness

    Item {
        id: line
        width: parent.width
        height: root.lineHeight
        y: (parent.height - height) / 2
        Behavior on height {
            enabled: Appearance.animationsEnabled
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: ColorUtils.applyAlpha(root.ink, 0.2)
        }
        Rectangle {
            // Never shorter than its own round ends.
            width: root.shownShare > 0 ? Math.max(height, parent.width * root.shownShare) : 0
            height: parent.height
            radius: height / 2
            color: root.fill
        }
    }

    Repeater {
        model: root.length > 0 ? root.marks : []

        Rectangle {
            required property var modelData
            readonly property bool passed: modelData <= root.previewPosition
            x: Math.round(root.width * modelData / root.length)
            y: line.y - height - 3
            width: 1
            height: passed ? 6 : 4
            visible: modelData >= 0 && modelData <= root.length
            color: root.ink
            opacity: passed ? 0.8 : 0.35
        }
    }

    // Handle: a dot riding the end of the played part.
    Rectangle {
        width: root.engaged && root.canSeek ? root.handleSize : 0
        height: width
        radius: width / 2
        x: Math.max(0, Math.min(root.width, root.width * root.shownShare)) - width / 2
        y: line.y + line.height / 2 - height / 2
        color: root.fill
        visible: width > 0
        Behavior on width {
            enabled: Appearance.animationsEnabled
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }
    }

    // What is at the pointer.
    Rectangle {
        id: bubble
        visible: opacity > 0
        opacity: root.describe && root.engaged && root.length > 0 ? 1 : 0
        Behavior on opacity {
            enabled: Appearance.animationsEnabled
            NumberAnimation { duration: 140 }
        }
        readonly property color tone: ColorUtils.isDark(root.ink) ? "#ffffff" : "#111111"
        width: Math.min(root.width, bubbleText.implicitWidth + 24)
        height: bubbleText.implicitHeight + 12
        x: Math.max(0, Math.min(root.width - width, area.mouseX - width / 2))
        y: line.y - height - 16
        radius: height / 2
        color: root.ink

        StyledText {
            id: bubbleText
            anchors.centerIn: parent
            width: Math.min(implicitWidth, root.width - 24)
            text: bubble.visible && root.describe ? root.describe(root.pointed) : ""
            font.pixelSize: Appearance.font.pixelSize.small
            elide: Text.ElideRight
            color: bubble.tone
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.canSeek && root.length > 0
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        onPressed: root._held = root.pointed
        onPositionChanged: {
            if (pressed)
                root._held = root.pointed;
        }
        onReleased: root._send()
        onCanceled: root._held = -1
        onWheel: wheel => {
            const step = wheel.angleDelta.y > 0 ? 5 : -5;
            root._held = Math.max(0, Math.min(root.length, root.previewPosition + step));
            wheelSeek.restart();
        }
    }
}
