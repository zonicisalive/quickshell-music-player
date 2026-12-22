import QtQuick
import "folio.js" as Folio

// A space with depth, seen in perspective, for the FolioPlanes in it. The point
// aimX, aimY, aimZ sits in the middle of the view at its natural size, and the
// whole space can be turned about it.
Item {
    id: space
    anchors.fill: parent

    property real aimX: 0
    property real aimY: 0
    property real aimZ: 0
    property real yaw: 0
    property real pitch: 0
    property real roll: 0
    property real zoom: 1
    // How far off the viewer stands: nearer is more dramatic.
    property real distance: Math.max(width, height) * 1.1
    property real middleX: width / 2
    property real middleY: height / 2

    // Without the perspective, for working out what faces the viewer.
    readonly property var stance: Folio.chain([
        Folio.scaled(space.zoom), Folio.turnedZ(space.roll), Folio.turnedX(space.pitch), Folio.turnedY(space.yaw),
        Folio.moved(-space.aimX, -space.aimY, -space.aimZ)
    ])
    readonly property var view: Folio.chain([Folio.lens(space.distance, space.middleX, space.middleY), space.stance])

    // How near the viewer a point is: 0 on the aimed-at plane, 1 at the eye.
    function nearness(x: real, y: real, z: real): real {
        return Folio.carried(space.stance, x, y, z).z / space.distance;
    }
    // Whether the front of a plane placed by `m` is to be seen.
    function faces(m: var): bool {
        const all = Folio.chain([space.stance, m]);
        return all[2] * -all[3] + all[6] * -all[7] + all[10] * (space.distance - all[11]) > 0;
    }
}
