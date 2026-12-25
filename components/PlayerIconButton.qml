import QtQuick
import "../common"

// A round icon button drawn in one ink. `solid` fills it with that ink and
// cuts the icon out in `paper`; `lit` marks a switch that is on.
RippleButton {
    id: root

    property string glyph: ""
    // A word or number in place of the icon.
    property string label: ""
    property string tip: ""
    property color ink: Appearance.colors.colOnLayer0
    property color paper: Appearance.colors.colLayer0
    property bool solid: false
    property bool lit: false
    property real size: 36
    property real iconSize: Math.round(size * 0.52)

    implicitWidth: label === "" ? size : Math.max(size, words.implicitWidth + size * 0.44)
    implicitHeight: size
    buttonRadius: size / 2
    colBackground: solid ? ink : ColorUtils.applyAlpha(ink, lit ? 0.14 : 0)
    colBackgroundHover: ColorUtils.applyAlpha(ink, solid ? 0.84 : lit ? 0.22 : 0.12)
    colRipple: ColorUtils.applyAlpha(solid ? paper : ink, 0.24)

    scale: root.pressed ? 0.9 : 1
    Behavior on scale {
        enabled: Appearance.animationsEnabled
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    contentItem: Item {
        MaterialSymbol {
            anchors.centerIn: parent
            visible: root.label === ""
            text: root.glyph
            iconSize: root.iconSize
            fill: root.solid || root.lit ? 1 : 0
            color: root.solid ? root.paper : root.ink
        }
        StyledText {
            id: words
            anchors.centerIn: parent
            text: root.label
            font.pixelSize: Math.round(root.size * 0.36)
            font.weight: Font.DemiBold
            font.features: ({ tnum: 1 })
            color: root.solid ? root.paper : root.ink
        }
    }

    StyledToolTip {
        text: root.tip
        visible: root.tip !== "" && root.hovered
    }
}
