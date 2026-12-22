import QtQuick
import "../common"

// A line about the song. With another `song` the old line slides out and the
// new one in, the way the songs go; any other change of the text just shows.
Item {
    id: root
    property string text: ""
    property string song: ""
    // 1 when the next song comes in from the right, -1 from the left.
    property int way: 1

    property real pixelSize: Appearance.font.pixelSize.normal
    property int weight: Font.Normal
    property real letterSpacing: 0
    property var features: ({})
    property color color: Appearance.colors.colOnLayer0
    property int horizontalAlignment: Text.AlignLeft
    property int wrapMode: Text.NoWrap
    property int maximumLineCount: 1
    property real lineHeight: 1

    implicitWidth: line.implicitWidth
    implicitHeight: line.implicitHeight

    property string _shown: ""
    property string _song: ""
    property string _gone: ""
    property real _t: 1
    readonly property real _reach: root.pixelSize * 2.2
    readonly property real _out: Math.min(1, root._t / 0.5)
    readonly property real _in: 1 - Math.pow(1 - Math.max(0, (root._t - 0.25) / 0.75), 3)

    // Later, for the text and the song to have changed both.
    function _settle(): void {
        if (root._song !== root.song && root._song !== "" && root._shown !== root.text && Appearance.animationsEnabled) {
            root._gone = root._shown;
            root._t = 0;
            slide.restart();
        }
        root._song = root.song;
        root._shown = root.text;
    }
    onTextChanged: Qt.callLater(root._settle)
    onSongChanged: Qt.callLater(root._settle)
    Component.onCompleted: root._settle()

    NumberAnimation { id: slide; target: root; property: "_t"; from: 0; to: 1; duration: 680 }

    component Line: StyledText {
        width: root.width
        font.pixelSize: root.pixelSize
        font.weight: root.weight
        font.letterSpacing: root.letterSpacing
        font.features: root.features
        color: root.color
        horizontalAlignment: root.horizontalAlignment
        wrapMode: root.wrapMode
        maximumLineCount: root.maximumLineCount
        lineHeight: root.lineHeight
        elide: Text.ElideRight
    }
    Line {
        text: root._gone
        visible: root._t < 0.5
        x: -root.way * root._reach * root._out * root._out
        opacity: 1 - root._out
    }
    Line {
        id: line
        text: root._shown
        x: root.way * root._reach * (1 - root._in)
        opacity: root._in
    }
}
