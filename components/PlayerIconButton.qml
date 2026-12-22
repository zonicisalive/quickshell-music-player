import QtQuick
import "../common"

// A round icon button drawn in one ink. `solid` fills it with that ink and
// cuts the icon out in `paper`; `lit` marks a switch that is on.
RippleButton {
    id: root

    property string glyph: ""
    property string tip: ""
    property color ink: Appearance.colors.colOnLayer0
    property color paper: Appearance.colors.colLayer0
    property bool solid: false
    property bool lit: false
    property real size: 36
    property real iconSize: Math.round(size * 0.52)

    implicitWidth: size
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
            text: root.glyph
            iconSize: root.iconSize
            fill: root.solid || root.lit ? 1 : 0
            color: root.solid ? root.paper : root.ink
        }
    }

    StyledToolTip {
        text: root.tip
        visible: root.tip !== "" && root.hovered
    }
}
