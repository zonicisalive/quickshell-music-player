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
    // Where the whole of it is while the page goes over to another scene, or null.
    property var travel: null
    // How far off the viewer stands: nearer is more dramatic.
    property real distance: Math.max(width, height) * 1.1
    property real middleX: width / 2
    property real middleY: height / 2

    // Without the perspective, for working out what faces the viewer. Both are worked
    // out once for all that has changed in a frame, not once for each: everything in
    // the space follows from them.
    property var stance: Folio.moved(0, 0, 0)
    property var view: Folio.moved(0, 0, 0)
    property bool stale: true
    // Both are new. For scenes that place their planes themselves, once a frame.
    signal settled()
    // Whoever has this one calls settle() at a pace of his own.
    property bool held: false
    onHeldChanged: Qt.callLater(space.settle)
    function touch(): void {
        if (space.stale)
            return;
        space.stale = true;
        if (!space.held)
            Qt.callLater(space.settle);
    }
    function settle(): void {
        if (!space.stale)
            return;
        space.stale = false;
        let m = Folio.times(Folio.scaled(space.zoom), Folio.turnedZ(space.roll));
        m = Folio.times(Folio.times(m, Folio.turnedX(space.pitch)), Folio.times(Folio.turnedY(space.yaw), Folio.moved(-space.aimX, -space.aimY, -space.aimZ)));
        space.stance = space.travel ? Folio.times(space.travel, m) : m;
        space.view = Folio.times(Folio.lens(space.distance, space.middleX, space.middleY), space.stance);
        space.settled();
    }
    onAimXChanged: touch()
    onAimYChanged: touch()
    onAimZChanged: touch()
    onYawChanged: touch()
    onPitchChanged: touch()
    onRollChanged: touch()
    onZoomChanged: touch()
    onDistanceChanged: touch()
    onMiddleXChanged: touch()
    onMiddleYChanged: touch()
    onTravelChanged: touch()
    Component.onCompleted: settle()

    // How near the viewer a point is: 0 on the aimed-at plane, 1 at the eye.
    function nearness(x: real, y: real, z: real): real {
        return Folio.carried(space.stance, x, y, z).z / space.distance;
    }
    // Whether the front of a plane placed by `m` is to be seen.
    function faces(m: var): bool {
        const all = Folio.times(space.stance, m);
        return all[2] * -all[3] + all[6] * -all[7] + all[10] * (space.distance - all[11]) > 0;
    }
}
