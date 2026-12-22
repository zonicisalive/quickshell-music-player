import QtQuick
import "folio.js" as Folio

// A small label, inverted, that opens out from its left edge.
Item {
    id: tag
    required property var page
    property string text: ""
    property color ink: "black"
    property color paper: "white"
    property real size: 20
    property real open: 1
    implicitWidth: label.implicitWidth + size * 1.1
    implicitHeight: size * 1.6
    clip: open < 1

    Rectangle {
        width: parent.width * Math.min(1, tag.open * 1.5)
        height: parent.height
        color: tag.ink
    }
    FolioText {
        id: label
        page: tag.page
        face: "heavy"
        size: tag.size
        text: tag.page.shape("heavy", tag.text)
        x: tag.size * 0.55 - parent.width * Math.max(0, 1.5 - 1.5 * tag.open)
        height: parent.height
        tone: tag.paper
    }
}
